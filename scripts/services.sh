#!/usr/bin/env bash
# The Swift of the native services an app uses, and of no other:
#   scripts/services.sh <archive> <folder>
#   scripts/services.sh names <archive>       only their names, one a line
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

[ $# -eq 2 ] || stop "usage: services.sh <archive> <folder>, or services.sh names <archive>"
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
    arguments+="$(perl -pe 's/^(.)/\l$1/' <<< "$name"): .made(Live$name()), "
done
cat > "$folder/LiveServices.swift" << SWIFT
// Written by scripts/services.sh from what the app's Roc uses: do not change it.

extension Services {
    /// The live services this app uses, each made as the app starts. It was built with no other.
    /// \`native\` makes the services the app brings itself.
    static func live(native: @escaping @MainActor (String) -> (any NativeService)? = { _ in nil }) -> Services {
        Services(
            ${arguments}native: native)
    }
}
SWIFT
