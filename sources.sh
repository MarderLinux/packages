#!/bin/sh
# Collects the sources of the published packages from their original addresses.
#
#   sources.sh RECIPES INDEX PUBLISHED COMMAND...
#
# RECIPES is the directory with the recipes, INDEX the index of the published
# packages. PUBLISHED lists the files that are already stored, one name per line.
# Every source is fetched, compared with the checksum in its recipe and given to
# COMMAND as its last word. Only one file at a time is on the disk.
set -eu
export LC_ALL=C

[ $# -ge 4 ] || { echo "usage: sources.sh RECIPES INDEX PUBLISHED COMMAND..." >&2; exit 1; }
recipes=$(cd "$1" && pwd)
index=$2
published=$3
shift 3
[ -s "$index" ] && [ -f "$published" ] || { echo "error: index or list of files is missing" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tab=$(printf '\t')

# A part has the sources of the recipe that builds it
sed 1d "$index" | cut -f 1-2 | while IFS=$tab read -r name version; do
	owner=$name
	[ ! -f "$recipes/$name/part-of" ] || owner=$(cat "$recipes/$name/part-of")
	if [ ! -f "$recipes/$owner/version" ] || [ "$version" != "$(cat "$recipes/$owner/version")-$(cat "$recipes/$owner/release")" ]; then
		echo "the recipe of $name $version is another version" >&2
		echo "$name" >> "$work/bad"
		continue
	fi
	[ ! -s "$recipes/$owner/sources" ] || paste "$recipes/$owner/checksums" "$recipes/$owner/sources"
done | sort -u > "$work/list"

stored=0
cat "$published" > "$work/stored"
while IFS=$tab read -r sum url; do
	# The checksum in the name keeps files apart that are called the same
	file=$(echo "$sum" | cut -c 1-12)-$(echo "${url##*/}" | tr -c 'A-Za-z0-9._\n-' _)
	! grep -qxF "$file" "$work/stored" || continue
	if ! curl -fsSL --retry 3 --max-time 1200 -o "$work/$file" "$url"; then
		echo "cannot fetch $url" >&2
		echo "$url" >> "$work/bad"
	elif [ "$(sha256sum "$work/$file" | cut -d ' ' -f 1)" != "$sum" ]; then
		echo "wrong checksum: $url" >&2
		echo "$url" >> "$work/bad"
	else
		"$@" "$work/$file" < /dev/null
		# Two recipes may use the same file from different addresses
		echo "$file" >> "$work/stored"
		stored=$((stored + 1))
	fi
	rm -f "$work/$file"
done < "$work/list"
echo "$stored new sources, $(wc -l < "$work/list") in total"
[ ! -s "$work/bad" ] || { echo "error: $(wc -l < "$work/bad") problems, see above" >&2; exit 1; }
