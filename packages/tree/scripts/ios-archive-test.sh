#!/usr/bin/env bash
# Tests ios-archive.sh on archives made here: given relative paths, it writes an iOS archive whose
# object has no macOS stamp (the archive it read had one); given an archive with no objects, it
# fails naming it.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0
cd "$work"
echo 'int answer(void) { return 42; }' > answer.c
clang -c -target arm64-apple-macos14 answer.c -o answer.o
ar rcs mac.a answer.o
echo 'not an object' > note.txt
ar rc empty.a note.txt 2> ar.log # ranlib warns that the note is no object: the point

stamps() { otool -l "$1" | grep -c LC_BUILD_VERSION || true; }
if "$here/ios-archive.sh" mac.a out/ios.a > run.log 2>&1 && [ -f out/ios.a ] \
    && [ "$(stamps mac.a)" -gt 0 ] && [ "$(stamps out/ios.a)" -eq 0 ]; then
    echo "ok   relative paths: the iOS archive is written, its macOS stamp gone"
else
    echo "FAIL relative paths: stamps in mac.a $(stamps mac.a), in out/ios.a $(stamps out/ios.a 2>&1)"
    cat run.log
    failed=1
fi
if "$here/ios-archive.sh" empty.a out/empty.a > empty.log 2>&1; then
    echo "FAIL an archive with no objects was taken"
    failed=1
elif grep -q "empty.a holds no objects" empty.log; then
    echo "ok   an archive with no objects fails, naming it"
else
    echo "FAIL an archive with no objects failed, but not naming it:"
    cat empty.log
    failed=1
fi
exit "$failed"
