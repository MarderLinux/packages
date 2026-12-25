#!/bin/sh
# Tests sources.sh and store.sh with small files on this computer: test-sources.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
cd "$t" || exit 1
mkdir web store
passed=0 failed=0
result() { if [ "$1" = 0 ]; then passed=$((passed + 1)); echo "ok      $2"; else failed=$((failed + 1)); echo "FAILED  $2"; cat out; fi; }
says() { grep -qF "$1" out; }

# recipe NAME FILE..., version 1.0-1
recipe() {
	mkdir -p "recipes/$1"; echo 1.0 > "recipes/$1/version"; echo 1 > "recipes/$1/release"
	r=recipes/$1; shift
	for f in "$@"; do
		mkdir -p "web/${f%/*}"; echo "content of $f" > "web/$f"
		echo "file://$t/web/$f" >> "$r/sources"
		sha256sum "web/$f" | cut -d ' ' -f 1 >> "$r/checksums"
	done
}
recipe app a/v1.tar.gz a/fix+more.patch
recipe lib b/v1.tar.gz
recipe own
mkdir recipes/lib-part; echo lib > recipes/lib-part/part-of
{ echo "emperor-index 1 rolling x86_64 1"; for n in app lib lib-part own; do printf '%s\t1.0-1\tx86_64\n' $n; done; } > index
run() { sh "$here/sources.sh" recipes index stored cp -t store > out 2>&1; }

: > stored; run; result $? "all sources"
[ "$(ls store | wc -l)" = 3 ]; result $? "files with the same name stay apart, parts add nothing"
says "3 new sources, 3 in total"; result $? "counts them"
[ -z "$(ls store | grep '+')" ]; result $? "no character that GitHub would change"
ls store > stored; rm store/*; run; result $? "nothing new"
[ -z "$(ls store)" ]; result $? "fetches nothing again"
recipe twin c/v1.tar.gz; cp web/a/v1.tar.gz web/c/v1.tar.gz; sed -n 1p recipes/app/checksums > recipes/twin/checksums
printf 'twin\t1.0-1\tx86_64\n' >> index; : > stored; run; result $? "two addresses of the same file"
says "3 new sources, 4 in total"; result $? "store it once"
: > stored; rm store/*; echo changed > web/b/v1.tar.gz; ! run; result $? "a changed source is an error"
says "wrong checksum"; result $? "and named"
[ "$(ls store | wc -l)" = 2 ]; result $? "the others are stored"
rm web/b/v1.tar.gz; ! run; result $? "a missing source is an error"
says "cannot fetch"; result $? "and named"
echo 2 > recipes/app/release; ! run; result $? "a recipe of another version is an error"
says "another version"; result $? "and named"

# A small gh that keeps releases as directories
mkdir bin releases
cat > bin/gh <<'EOF'
#!/bin/sh
d=$GH_TEST/$3
case $2 in
view) [ -d "$d" ] || exit 1; [ "${4:-}" != --json ] || ls "$d" ;;
create) mkdir "$d" ;;
upload) [ "$(ls "$d" | wc -l)" -lt 3 ] && cp "$4" "$d/" ;;
esac
EOF
chmod 755 bin/gh
store() { PATH=$t/bin:$PATH GH_TEST=$t/releases LIMIT=3 sh "$here/store.sh" "$@"; }
store list place > names; result $? "the first release is created"
[ ! -s names ] && [ "$(cat place)" = "1 0" ]; result $? "and is empty"
ok=0; for n in 1 2 3 4 5 6 7; do echo $n > "f$n"; store add place "f$n" || ok=1; done; result $ok "more files than one release can hold"
[ "$(ls releases | tr '\n' ' ')" = "sources sources-2 sources-3 " ]; result $? "are in several releases"
store list place | sort > names; [ "$(tr '\n' ' ' < names)" = "f1 f2 f3 f4 f5 f6 f7 " ]; result $? "the list has all of them"
[ "$(cat place)" = "3 1" ]; result $? "and the next file goes to the last release"
echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
