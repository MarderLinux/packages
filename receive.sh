#!/bin/sh
# Checks new packages before they are published. Nothing is changed outside of DIRECTORY.
#
#   receive.sh DIRECTORY KEYS
#
# DIRECTORY holds index, index.sig, the new packages and .published, a list of
# "NAME CHECKSUM" lines of the packages that are online already. Large packages may
# come in pieces called FILE.piece-aa, FILE.piece-ab and so on. KEYS is a directory
# with public keys.
set -eu
export LC_ALL=C

[ $# = 2 ] || { echo "usage: receive.sh DIRECTORY KEYS" >&2; exit 1; }
keys=$(cd "$2" && pwd)
cd "$1"
die() { echo "error: $*" >&2; exit 1; }
sum() { sha256sum "$1" | cut -d ' ' -f 1; }

[ -s index ] && [ -s index.sig ] || die "index or index.sig is missing"
[ -f .published ] || : > .published

good=
for key in "$keys"/*.pem; do
	[ -f "$key" ] || continue
	! openssl pkeyutl -verify -rawin -pubin -inkey "$key" -in index -sigfile index.sig >/dev/null 2>&1 || good=$key
done
[ -n "$good" ] || die "the signature of the index does not belong to a known key"

read -r magic format channel arch _ < index
[ "$magic $format" = "moth-index 1" ] || die "this is not an index"
case $channel in rolling|stable) ;; *) die "unknown channel $channel" ;; esac
case $arch in x86_64) ;; *) die "unknown processor type $arch" ;; esac

for first in *.piece-aa; do
	[ -f "$first" ] || continue
	name=${first%.piece-aa}
	cat "$name".piece-* > "$name"
	rm -f "$name".piece-*
done

tab=$(printf '\t')
tail -n +2 index > .list
missing=0
while IFS=$tab read -r name version type want _; do
	file=$name-$version-$type.moth.tar.zst
	case $file in *[!A-Za-z0-9._+-]*|.*) die "bad file name: $file" ;; esac
	echo "$file" >> .names
	if [ -f "$file" ]; then
		[ "$(sum "$file")" = "$want" ] || die "$file is damaged"
	elif ! grep -qxF "$file $want" .published; then
		echo "missing: $file" >&2
		missing=$((missing + 1))
	fi
done < .list
[ "$missing" = 0 ] || die "$missing packages are neither here nor online"

for file in *; do
	case $file in index|index.sig) continue ;; esac
	grep -qxF "$file" .names || die "$file is not in the index"
done
# A published file never changes its content
while read -r file have; do
	[ ! -f "$file" ] || [ "$(sum "$file")" = "$have" ] || die "$file is online with another content, raise the release"
done < .published
echo "$channel-$arch"
