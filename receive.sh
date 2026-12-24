#!/bin/sh
# Checks new packages before they are published.
#
#   receive.sh DIRECTORY KEYS ONLINE
#
# DIRECTORY holds index, index.sig and the new packages. Large packages may come in
# pieces called FILE.piece-aa, FILE.piece-ab and so on. KEYS is a directory with
# public keys. ONLINE is a directory with the state of the release: index, empty if
# nothing is online yet, and published, a list of "NAME CHECKSUM" lines. The names
# of the checked packages that have to be uploaded are written to ONLINE/upload.
set -eu
export LC_ALL=C

[ $# = 3 ] || { echo "usage: receive.sh DIRECTORY KEYS ONLINE" >&2; exit 1; }
keys=$(cd "$2" && pwd)
online=$(cd "$3" && pwd)
cd "$1"
die() { echo "error: $*" >&2; exit 1; }
sum() { sha256sum "$1" | cut -d ' ' -f 1; }

[ -f "$online/index" ] && [ -f "$online/published" ] || die "the state of the release is missing"
# Links and hidden files could get around the checks below
odd=$(find . -path ./.github -prune -o ! -path . \( ! -type f -o -name '.*' \) -print | head -n 1)
[ -z "$odd" ] || die "$odd is not a normal file"
[ -s index ] && [ -s index.sig ] || die "index or index.sig is missing"

good=
for key in "$keys"/*.pem; do
	[ -f "$key" ] || continue
	! openssl pkeyutl -verify -rawin -pubin -inkey "$key" -in index -sigfile index.sig >/dev/null 2>&1 || good=$key
done
[ -n "$good" ] || die "the signature of the index does not belong to a known key"

read -r magic format channel arch time _ < index
[ "$magic $format" = "emperor-index 1" ] || die "this is not an index"
case $channel in rolling|stable) ;; *) die "unknown channel $channel" ;; esac
case $arch in x86_64) ;; *) die "unknown processor type $arch" ;; esac
case $time in ''|*[!0-9]*) die "the index has no time" ;; esac
if [ -s "$online/index" ]; then
	read -r _ _ _ _ last _ < "$online/index"
	case $last in ''|*[!0-9]*) die "the index that is online has no time" ;; esac
	[ "$time" -gt "$last" ] || die "the index is not newer than the one that is online"
fi

for first in *.piece-aa; do
	[ -f "$first" ] || continue
	name=${first%.piece-aa}
	cat "$name".piece-* > "$name"
	rm -f "$name".piece-*
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tab=$(printf '\t')
tail -n +2 index > "$work/list"
: > "$work/names"
: > "$work/upload"
missing=0
while IFS=$tab read -r name version type want _; do
	file=$name-$version-$type.emperor.tar.zst
	case $file in *[!A-Za-z0-9._+-]*|.*) die "bad file name: $file" ;; esac
	echo "$file" >> "$work/names"
	if [ -f "$file" ]; then
		[ "$(sum "$file")" = "$want" ] || die "$file is damaged"
		grep -qxF "$file $want" "$online/published" || echo "$file" >> "$work/upload"
	elif ! grep -qxF "$file $want" "$online/published"; then
		echo "missing: $file" >&2
		missing=$((missing + 1))
	fi
done < "$work/list"
[ "$missing" = 0 ] || die "$missing packages are neither here nor online"

for file in *; do
	case $file in index|index.sig) continue ;; esac
	grep -qxF "$file" "$work/names" || die "$file is not in the index"
done
# A published package never changes its content, only the index does
while read -r file have; do
	case $file in index|index.sig) continue ;; esac
	[ ! -f "$file" ] || [ "$(sum "$file")" = "$have" ] || die "$file is online with another content, raise the release"
done < "$online/published"
cp "$work/upload" "$online/upload"
echo "$channel-$arch"
