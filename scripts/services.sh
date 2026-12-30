#!/usr/bin/env bash
# The Swift of the native services an app uses, and of no other:
#   scripts/services.sh <archive> <folder>
# Each effect that needs iOS calls the host's empty function for its service (platform/Service.roc), and Roc
# drops what the app cannot reach. So the calls left in the app's archive (`roc build`'s, for macOS or iOS) name
# the services it uses. <folder>, which is made, or emptied of an earlier run's files, gets a link to each one's
# live Swift (platform/host/Live*.swift) and `Services.live()`, which makes those. Compile its files with the
# rest of platform/host.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
archive=${1:?usage: services.sh <archive> <folder>}
folder=${2:?usage: services.sh <archive> <folder>}
every=(AddressBook Settings FileImport Storage Dates Notifications Http)

stop() {
    echo "services.sh: $1" >&2
    exit 1
}

# The calls the archive leaves to the host: `_roc_uses_address_book` is AddressBook.
symbols=$(nm -u "$archive") || stop "cannot read $archive"
used=" $(sed -n 's/^_roc_uses_//p' <<< "$symbols" | sort -u | perl -pe 's/(?:^|_)([a-z])/\U$1/g; s/\n/ /')"
for name in $used; do
    case " ${every[*]} " in *" $name "*) ;; *) stop "$archive uses $name, which this script does not know: add it to \`every\`" ;; esac
done

mkdir -p "$folder"
rm -f "$folder"/Live*.swift
arguments=""
for name in "${every[@]}"; do
    linked=".left"
    if [[ "$used" == *" $name "* ]]; then
        ln -s "$root/platform/host/Live$name.swift" "$folder/Live$name.swift"
        linked=".made(Live$name())"
    fi
    arguments+="${arguments:+,
            }$(perl -pe 's/^(.)/\l$1/' <<< "$name"): $linked"
done
cat > "$folder/LiveServices.swift" << SWIFT
// Written by scripts/services.sh from what the app's Roc uses: do not change it.

extension Services {
    /// The live services this app uses, each made as the app starts. It was built with no other.
    /// \`native\` makes the services the app brings itself.
    static func live(native: @escaping @MainActor (String) -> (any NativeService)? = { _ in nil }) -> Services {
        Services(
            $arguments,
            native: native)
    }
}
SWIFT
