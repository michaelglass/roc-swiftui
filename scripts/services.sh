#!/usr/bin/env bash
# The Swift of the native services an app uses, and of no other:
#   scripts/services.sh <archive> <folder>
#   scripts/services.sh names <archive>       only their names, one a line
#   scripts/services.sh ready <file>          instead, a `Services.live()` with every service there is, which makes those
#                                             the app's Info.plist names (scripts/ready-mac.sh)
# Each effect that needs iOS calls the host's empty function for its service (platform/Service.roc), and Roc
# drops what the app cannot reach. So the calls left in the app's archive (`roc build`'s, for macOS or iOS) name
# the services it uses. <folder>, which is made, or emptied of an earlier run's files, gets a link to each one's
# live Swift (platform/live) and `Services.live()`, which makes those. Compile its files with
# platform/host.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
live="$root/platform/live"

stop() {
    echo "services.sh: $1" >&2
    exit 1
}

# `names archive`: the calls the archive leaves to the host: `_roc_uses_address_book` is AddressBook. Read as bytes:
# a Mac without Xcode has no `nm`.
names() {
    [ -s "$1" ] || stop "cannot read $1"
    perl -0777 -ne 'my %used; $used{$1} = 1 while /\b_roc_uses_([a-z_]+)/g; for (sort keys %used) { s/(?:^|_)([a-z])/\U$1/g; print "$_\n" }' "$1"
}

# `live_swift arguments before from`: the Swift of `Services.live()`: what its body begins with is `before`.
live_swift() {
    cat << SWIFT
// Written by scripts/services.sh$3: do not change it.
import Foundation

extension Services {
    /// The live services this app uses, each made as the app starts.
    /// \`native\` makes the services the app brings itself.
    static func live(native: @escaping @MainActor (String) -> (any NativeService)? = { _ in nil }) -> Services {
        $2Services(
            ${1}native: native)
    }
}
SWIFT
}

# `field Name`: its name in `Services`.
field() { perl -pe 's/^(.)/\l$1/' <<< "$1"; }

[ $# -eq 2 ] || stop "usage: services.sh <archive> <folder>, services.sh names <archive>, or services.sh ready <file>"
if [ "$1" = ready ]; then
    arguments=""
    for file in "$live"/Live*.swift; do
        name=$(basename "$file" .swift)
        name=${name#Live}
        arguments+="$(field "$name"): uses.contains(.$(field "$name")) ? .made(Live$name()) : .left, "
    done
    live_swift "$arguments" 'let uses = Service.written(in: Bundle.main)
        return ' " from platform/live" > "$2"
    exit
fi
if [ "$1" = names ]; then
    names "$2"
    exit
fi
archive=$1
folder=$2
used=$(names "$archive")

mkdir -p "$folder"
rm -f "$folder"/Live*.swift
# Swift takes them in the order `Services` has them, which is alphabetical, as `used` is.
arguments=""
for name in $used; do
    [ -f "$live/Live$name.swift" ] || stop "$archive uses $name, which has no $live/Live$name.swift"
    ln -s "$live/Live$name.swift" "$folder/Live$name.swift"
    arguments+="$(field "$name"): .made(Live$name()), "
done
live_swift "$arguments" "" " from what the app's Roc uses" > "$folder/LiveServices.swift"
