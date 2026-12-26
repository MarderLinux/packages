#!/bin/sh
# Tests plan.sh with short lists: test-plan.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
cd "$t" || exit 1
passed=0 failed=0
is() { if [ "$1" = "$2" ]; then passed=$((passed + 1)); echo "ok      $3"; else failed=$((failed + 1)); printf 'FAILED  %s\n%s\n-- instead of\n%s\n' "$3" "$1" "$2"; fi; }
# index NAME[:NEEDS]..., all with version 1-1, NAME=VERSION for another one
index() {
	echo "emperor-index 1 rolling x86_64 1"
	for p in "$@"; do
		needs=${p#*:}; [ "$needs" != "$p" ] || needs=; p=${p%%:*}
		version=${p#*=}; [ "$version" != "$p" ] || version=1-1
		printf '%s\t%s\tany\t0\t1\t%s\tText\n' "${p%%=*}" "$version" "$(echo "$needs" | tr + ' ')"
	done
}
file() { echo "$1-${2:-1-1}-any.emperor.tar.zst"; }
plan() { sh "$here/plan.sh" new online first 2>&1; }
short() { sed 's/-any.emperor.tar.zst//'; }
mkdir online; echo base > first

index base:lib lib app > new; : > online/index; : > online/files; for p in base lib app; do file $p; done > online/upload
is "$(plan | short)" "upload 1 base-1-1
upload 1 lib-1-1
upload 2 app-1-1" "a first delivery keeps the packages of every system together"

index base lib app=1-2 more > new; index base lib app > online/index
{ echo "1 $(file base)"; echo "1 $(file lib)"; echo "1 $(file app)"; } > online/files; { file app 1-2; file more; } > online/upload
is "$(plan | short)" "upload 1 app-1-2
upload 2 more-1-1" "a known package stays, a new one goes to the second release"

echo "1 $(file app 1-0)" >> online/files
is "$(plan | short | head -n 1)" "delete 1 app-1-0" "what no index names is deleted first"
sed -i '$d' online/files; echo "2 $(file lib)" >> online/files
is "$(plan | short | head -n 1)" "delete 2 lib-1-1" "a file in two releases stays in one"

# 40 files at most: 38 packages, the index and its signature
export LIMIT=40
all=$(i=10; while [ $i -lt 47 ]; do echo p$i; i=$((i + 1)); done)
index base $all > online/index; { echo "1 $(file base)"; for p in $all; do echo "1 $(file $p)"; done; } > online/files
index base=1-2 $all > new; file base 1-2 > online/upload
is "$(plan | grep -c '^move 1 2 ')" 11 "a full first release gets room"
is "$(plan | short | tail -n 1)" "upload 1 base-1-2" "before the new files come"
is "$(plan | grep -c 'move.*base')" 0 "the packages of every system never move"
echo "1 $(file x)" >> online/files; index base=1-2 $all x > new
is "$(plan | short | head -n 1)" "move 1 2 x-1-1" "files that no system can know yet move first"
{ echo base; printf '%s\n' $all; } > first
is "$(plan | tail -n 1)" "error: the first release is full" "nothing happens when there is no room at all"
if plan > /dev/null; then r=0; else r=1; fi; is $r 1 "and it is an error"
echo base > first
index base $all > new; index base $all > online/index; n=0; : > online/upload; for p in $all; do n=$((n + 1)); [ $n -gt 38 ] || echo "2 $(file $p)"; done > online/files
index base $all q r > new; { file q; file r; } > online/upload; echo "2 $(file zz)" > /dev/null
is "$(plan | short)" "upload 2 q-1-1
upload 3 r-1-1" "a third release when the second one is full"
echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
