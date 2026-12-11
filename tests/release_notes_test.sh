#!/bin/bash
# tools/release_notes.ps1 (decision 324 amended (1)): which notes a client release publishes.
# A section is the notes; -NotesFile wins over it; with neither the release stops, never
# publishing Unreleased's held lines (v0.1.248, 12-10). And release_client.ps1 asks it among
# its checks. Tool only, a few seconds; no Godot.
cd "$(dirname "$0")/.." || exit 2
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fails=0
check() { if [ "$2" = 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }
notes() { powershell -NoProfile -ExecutionPolicy Bypass -File tools/release_notes.ps1 "$@" 2>&1 | tr -d '\r'; return "${PIPESTATUS[0]}"; }
win() { cygpath -w "$1"; }

printf '%s\n' '# Changelog' '' '## Unreleased' '' '- Held one.' '- Held two.' '' \
	'## v0.1.9' '' '- Shipped one.' '- Shipped two.' '' '## v0.1.8' '' '- Older.' > "$T/CHANGELOG.md"
printf '%s\n' "This build's changes will be listed once they've been checked." > "$T/note.txt"
printf '\n  \n' > "$T/blank.txt"
printf '%s\n' '## Unreleased' '' '- Held.' '' '## v0.1.7' '' '## v0.1.6' '' '- Six.' > "$T/EMPTY.md"
C=$(win "$T/CHANGELOG.md")

# 1. The version's section, without its heading: its bullets, no held line, no older one.
rm -f "$T/out.txt"
out=$(notes -Changelog "$C" -Tag v0.1.9 -OutFile "$(win "$T/out.txt")"); code=$?
body=$(tr -d '\r' < "$T/out.txt" 2>/dev/null)
[ $code = 0 ] && echo "$body" | grep -qx -- '- Shipped one.' && echo "$body" | grep -qx -- '- Shipped two.' \
	&& ! echo "$body" | grep -q 'Held\|Older\|^## '
check "a section: its bullets alone ($out)" $?

# 2. No section, no -NotesFile: a stop, naming the held lines; nothing written.
rm -f "$T/out.txt"
out=$(notes -Changelog "$C" -Tag v0.1.10 -OutFile "$(win "$T/out.txt")"); code=$?
[ $code = 1 ] && [ ! -s "$T/out.txt" ] && echo "$out" | grep -q "no '## v0.1.10' section and no -NotesFile"
check "no section, no file: stops (exit $code)" $?

# 3. No section, -NotesFile: that file as it is.
rm -f "$T/out.txt"
out=$(notes -Changelog "$C" -Tag v0.1.10 -OutFile "$(win "$T/out.txt")" -NotesFile "$(win "$T/note.txt")"); code=$?
[ $code = 0 ] && cmp -s "$T/note.txt" "$T/out.txt"
check "no section, a file: the file's line ($out)" $?

# 4. A section and -NotesFile: the file wins.
rm -f "$T/out.txt"
out=$(notes -Changelog "$C" -Tag v0.1.9 -OutFile "$(win "$T/out.txt")" -NotesFile "$(win "$T/note.txt")"); code=$?
[ $code = 0 ] && cmp -s "$T/note.txt" "$T/out.txt"
check "a section and a file: the file" $?

# 5. -NotesFile missing or blank: a stop.
out=$(notes -Changelog "$C" -Tag v0.1.9 -OutFile "$(win "$T/out.txt")" -NotesFile "$(win "$T/none.txt")"); code=$?
[ $code = 1 ] && echo "$out" | grep -q "is not a file"
check "a missing file: stops (exit $code)" $?
out=$(notes -Changelog "$C" -Tag v0.1.9 -OutFile "$(win "$T/out.txt")" -NotesFile "$(win "$T/blank.txt")"); code=$?
[ $code = 1 ] && echo "$out" | grep -q "holds no line"
check "a blank file: stops (exit $code)" $?

# 6. A heading with no line under it: a stop, not blank notes.
out=$(notes -Changelog "$(win "$T/EMPTY.md")" -Tag v0.1.7 -OutFile "$(win "$T/out.txt")"); code=$?
[ $code = 1 ] && echo "$out" | grep -q "section holds no line"
check "an empty section: stops (exit $code)" $?

# 7. release_client.ps1 takes -NotesFile, asks release_notes.ps1 before step 2, and no longer
#    falls back to the top section.
rc=tools/release_client.ps1
grep -q '\[string\]\$NotesFile' $rc && grep -q "release_notes.ps1') .*-NotesFile \$NotesFile" $rc \
	&& [ "$(grep -n 'release_notes.ps1' $rc | grep -v '^[0-9]*:#' | head -1 | cut -d: -f1)" -lt "$(grep -n '^# --- 2\.' $rc | cut -d: -f1)" ] \
	&& ! grep -qE 'the top section as it is|Set-Content \$notes "Release' $rc
check "release_client.ps1 asks it among its checks" $?

[ $fails = 0 ] && echo "release_notes_test: PASS" || echo "release_notes_test: FAIL ($fails)"
[ $fails = 0 ]
