#!/bin/sh
# Collects the packages that are not online yet for the branch "incoming".
#
#   prepare.sh REPOSITORY OUTPUT [ADDRESS]
#
# REPOSITORY is a directory with packages and a signed index. OUTPUT must not
# exist. ADDRESS is where the releases are, file:// works for tests. Packages above
# the size limit of GitHub are cut into pieces, receive.sh joins them again.
set -eu
export LC_ALL=C

[ $# = 2 ] || [ $# = 3 ] || { echo "usage: prepare.sh REPOSITORY OUTPUT [ADDRESS]" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
from=$1 to=$2 address=${3:-https://github.com/MothLinuxServer/packages/releases/download}
limit=${LIMIT:-94371840}
die() { echo "error: $*" >&2; exit 1; }

[ -s "$from/index" ] && [ -s "$from/index.sig" ] || die "no signed index in $from"
read -r _ _ channel arch _ < "$from/index"
mkdir "$to"
online=$(mktemp)
trap 'rm -f "$online"' EXIT
code=$(curl -sSL --retry 3 -o "$online" -w '%{http_code}' "$address/$channel-$arch/index") || code="error $?"
case $code in
	# 37: a file:// address without a file
	404|"error 37") : > "$online"; echo "Nothing is online in $channel-$arch yet." ;;
	200|000) ;;
	*) die "cannot find out what is online ($code)" ;;
esac

tab=$(printf '\t')
count=0
sed 1d "$from/index" > "$to/.list"
while IFS=$tab read -r name version type sum size _; do
	file=$name-$version-$type.moth.tar.zst
	! cut -f 1-4 "$online" | grep -qxF "$name$tab$version$tab$type$tab$sum" || continue
	count=$((count + 1))
	if [ "$size" -gt "$limit" ]; then
		split -b "$limit" "$from/$file" "$to/$file.piece-"
	else
		cp "$from/$file" "$to/$file"
	fi
done < "$to/.list"
rm "$to/.list"
cp "$from/index" "$from/index.sig" "$to/"
# GitHub reads the workflow from the branch that is pushed
mkdir -p "$to/.github/workflows"
cp "$here/.github/workflows/publish.yml" "$to/.github/workflows/"
echo "$count new packages for $channel-$arch, $(du -sm "$to" | cut -f 1) MB"
