#!/bin/sh
# Stores source archives in the releases sources, sources-2, sources-3 and so on.
# GitHub allows 1000 files in one release.
#
#   store.sh list PLACE     prints the names of all stored files and writes to PLACE
#                           which release is the last one and how many files it has
#   store.sh add PLACE FILE stores a file there, or in a new release if it is full
set -eu
limit=${LIMIT:-1000}
tag() { [ "$1" = 1 ] && echo sources || echo "sources-$1"; }
create() {
	gh release create "$(tag "$1")" --target main --title "$(tag "$1")" --notes "The source archives of the packages, as their authors published them. The recipes and patches are in https://github.com/MarderLinux/MarderLinuxServer." >&2
}

case ${1:-}:$# in
list:2)
	number=1
	gh release view sources >/dev/null 2>&1 || create 1
	while true; do
		names=$(gh release view "$(tag $number)" --json assets --jq '.assets[].name')
		[ -z "$names" ] || printf '%s\n' "$names"
		echo "$number $(printf '%s' "$names" | grep -c . || true)" > "$2"
		gh release view "$(tag $((number + 1)))" >/dev/null 2>&1 || break
		number=$((number + 1))
	done ;;
add:3)
	read -r number count < "$2"
	if [ "$count" -ge "$limit" ]; then
		number=$((number + 1))
		count=0
		create "$number"
	fi
	gh release upload "$(tag "$number")" "$3"
	echo "$number $((count + 1))" > "$2" ;;
*) echo "usage: store.sh list PLACE | store.sh add PLACE FILE" >&2; exit 1 ;;
esac
