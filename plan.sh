#!/bin/sh
# Decides which release a package goes to. GitHub allows 1000 files in one release, so
# CHANNEL-ARCH holds the index and the packages that most systems have, the others are
# in CHANNEL-ARCH-2, CHANNEL-ARCH-3 and so on.
#
#   plan.sh INDEX ONLINE FIRST
#
# INDEX is the new index. ONLINE is the directory of receive.sh, with index, upload and
# files, a list of "NUMBER NAME" lines of all packages in the releases. FIRST is a list
# of packages that always stay in the first release together with all they need.
# Prints the steps in their order:
#
#   delete NUMBER NAME       neither the new nor the last index names the file
#   move NUMBER NUMBER NAME  makes room in the first release
#   upload NUMBER NAME
set -eu
export LC_ALL=C

[ $# = 3 ] || { echo "usage: plan.sh INDEX ONLINE FIRST" >&2; exit 1; }
awk -F '\t' -v limit="${LIMIT:-1000}" -v first="$3" -v old="$2/index" -v files="$2/files" -v upload="$2/upload" '
	function keep(name,  list, count, i) {
		if (name in stay || !(name in needs)) return
		stay[name] = 1
		count = split(needs[name], list, " ")
		for (i = 1; i <= count; i++) keep(list[i])
	}
	# Nothing is printed when the plan does not work out
	function step(text) { steps[++total] = text }
	function fail(text) { print "error: " text > "/dev/stderr"; exit 1 }
	# The lowest release after the first one that has room
	function other(  n) {
		for (n = 2; have[n] >= most; n++) if (n == 9) fail("all releases are full")
		have[n]++
		return n
	}
	NR == 1 { next }
	{ file = $1 "-" $2 "-" $3 ".emperor.tar.zst"; want[file] = $1; needs[$1] = $6 }
	END {
		most = int(limit * 0.95)
		while ((getline line < first) > 0) if (line != "") keep(line)
		header = 1
		while ((getline line < old) > 0) {
			if (header) { header = 0; continue }
			split(line, v, "\t")
			was[v[1] "-" v[2] "-" v[3] ".emperor.tar.zst"] = v[1]
		}
		count = 0
		while ((getline line < files) > 0) {
			split(line, v, " ")
			# A file in two releases is left from a step that was interrupted
			if (!(v[2] in want) && !(v[2] in was) || v[2] in at) { step("delete " v[1] " " v[2]); continue }
			at[v[2]] = v[1]; have[v[1]]++; order[++count] = v[2]
			if (v[2] in was && v[1] == 1) known[was[v[2]]] = 1
		}
		# What systems with an older emperor have already stays where they look for it
		new = 0
		while ((getline line < upload) > 0) {
			name = want[line]
			if (name in stay || name in known) { mine[++new] = line } else others[++rest] = line
		}
		# The index and its signature need room too, and so does a second try
		over = have[1] + new + 2 - (limit - 10)
		if (over > 0) for (round = 1; round <= 2 && over > 0; round++) for (i = 1; i <= count && over > 0; i++) {
			file = order[i]
			if (at[file] != 1 || !(file in want) || want[file] in stay || (round == 1 && (file in was || want[file] in known))) continue
			at[file] = other(); have[1]--; over--
			step("move 1 " at[file] " " file)
		}
		if (over > 0) fail("the first release is full")
		for (i = 1; i <= new; i++) step("upload 1 " mine[i])
		for (i = 1; i <= rest; i++) { n = other(); step("upload " n " " others[i]) }
		for (i = 1; i <= total; i++) print steps[i]
	}' "$1"
