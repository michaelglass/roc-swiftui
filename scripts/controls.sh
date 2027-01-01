#!/usr/bin/env bash
# The Swift of the SwiftUI controls and modifiers an app uses, and of no other:
#   scripts/controls.sh <archive> <folder>
# Roc keeps only the text an app can reach, so the names in its archive, `roc-swiftui-control(slider)`, are of the
# controls it uses. They are that long because Roc puts a text of up to 23 bytes in the code itself, unreadable. <folder>, made, or
# emptied of an earlier run's files, gets a link to each one's Swift (packages/ui/controls) and the list of them.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -eq 2 ] || { echo "usage: controls.sh <archive> <folder>" >&2; exit 1; }
[ -s "$1" ] || { echo "controls.sh: cannot read $1" >&2; exit 1; }
mkdir -p "$2"
rm -f "$2"/*.swift
# Read as bytes: a Mac without Xcode has no `strings`.
names=$(perl -0777 -ne 'my %used; $used{$1} = 1 while /(roc-swiftui-(?:control|modifier)\([a-z0-9-]+\))/g; print "$_\n" for sort keys %used' "$1")
types=""
for file in "$root"/packages/ui/controls/*.swift; do
    tag=$(sed -n 's/^    static let tag = "\(.*\)"$/\1/p' "$file")
    if [ -n "$tag" ] && grep -qxF -- "$tag" <<< "$names"; then
        ln -s "$file" "$2/$(basename "$file")"
        types+="$(basename "$file" .swift).self, "
    fi
done
cat > "$2/UsedControls.swift" << SWIFT
// Written by scripts/controls.sh from what the app's Roc uses: do not change it.

/// The controls this app uses.
enum UsedControls {
    static let all: [any RocControl.Type] = [${types%, }]
}
SWIFT
