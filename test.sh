#!/bin/sh
# Tests receive.sh with small files and keys of its own: test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
cd "$t" || exit 1
mkdir keys base
for k in a b; do openssl genpkey -algorithm ed25519 -out $k.key 2>/dev/null; done
openssl pkey -in a.key -pubout -out keys/a.pem
sum() { sha256sum "$1" | cut -d ' ' -f 1; }
app=app-1.0-1-x86_64.emperor.tar.zst
lib=lib-2.0-1-x86_64.emperor.tar.zst
seq 1 90000 > base/$app
seq 1 500 > base/$lib

# index DIRECTORY TIME KEY
index() {
	{
		echo "emperor-index 1 rolling x86_64 $2"
		for n in app-1.0-1 lib-2.0-1; do
			f=$n-x86_64.emperor.tar.zst
			printf '%s\t%s\tx86_64\t%s\t1\n' "${n%%-*}" "${n#*-}" "$(sum "base/$f")"
		done
	} > "$1/index"
	openssl pkeyutl -sign -rawin -inkey "$3" -in "$1/index" -out "$1/index.sig"
}
index base 200 a.key

passed=0 failed=0
fresh() { rm -rf work online; cp -R base work; mkdir online; : > online/index; : > online/published; }
result() { if [ "$1" = 0 ]; then passed=$((passed + 1)); echo "ok      $2"; else failed=$((failed + 1)); echo "FAILED  $2"; cat out; fi; }
yes() { sh "$here/receive.sh" work keys online > out 2>&1; result $? "$1"; }
# no MESSAGE TEXT: has to be refused for this reason
no() {
	if sh "$here/receive.sh" work keys online > out 2>&1; then result 1 "$2"; return; fi
	grep -qF "$1" out; result $? "$2"
}

fresh; yes "a complete delivery"
[ "$(cat out)" = rolling-x86_64 ]; result $? "names the release"
[ "$(cat online/upload)" = "$(printf '%s\n' $app $lib)" ]; result $? "lists what has to be uploaded"
fresh; index work 200 b.key; no "known key" "a foreign key"
fresh; sed 's/x86_64 200/x86_64 201/' work/index > i; mv i work/index; no "known key" "a changed index that is still well-formed"
fresh; rm work/index.sig; no "index.sig is missing" "a missing signature"
fresh; echo x >> work/$app; no "is damaged" "a damaged package"
fresh; rm work/$lib; no "neither here nor online" "a missing package"
fresh; echo "$lib $(sum work/$lib)" > online/published; rm work/$lib; yes "a package that is online already"
[ "$(cat online/upload)" = $app ]; result $? "does not upload it again"
fresh; echo "$lib 0000" > online/published; no "another content" "other content under a published name"
# The release also lists the last index and its signature, they change with every delivery
fresh; index online 199 a.key; for f in index index.sig; do echo "$f $(sum online/$f)"; done > online/published; rm online/index.sig; yes "a second delivery"
[ "$(cat online/upload)" = "$(printf '%s\n' $app $lib)" ]; result $? "does not list the index as a package"
fresh; echo x > work/evil.sh; no "not in the index" "a file that is not in the index"
fresh; echo x > work/.x.emperor.tar.zst; no "not a normal file" "a hidden file"
fresh; echo evil.sh > work/.names; no "not a normal file" "a hidden list of names"
fresh; rm work/$lib; ln -s ../base/$lib work/$lib; no "not a normal file" "a link instead of a package"
fresh; mkdir work/sub; no "not a normal file" "a directory"
fresh; mkdir -p work/.github/workflows; echo x > work/.github/workflows/publish.yml; yes "the workflow in the delivery"
fresh; index online 199 a.key; yes "a newer index"
fresh; index online 200 a.key; no "not newer" "the same index again"
fresh; index online 201 a.key; no "not newer" "an older index with a good signature"
fresh; rm online/index; no "state of the release" "an unknown state of the release"
fresh; (cd work && split -b 100000 $app $app.piece- && rm $app); yes "a package in pieces"
[ "$(sum work/$app)" = "$(sum base/$app)" ]; result $? "joins the pieces"
echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
