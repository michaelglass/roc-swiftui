#!/usr/bin/env bash
# Makes, runs and packs an app whose folder holds only its main.roc and Info.plist (and, if it has
# any, Swift files of its own: in ios/ for the phone, mac/ for the Mac, native/ for both). Everything
# else is this repository's, or its release's: the `roc-swiftui` command (scripts/roc-swiftui.sh) runs
# this file from the release an app names.
#   scripts/app.sh new <folder> <name>          a new app: a counter, to change into yours
#   scripts/app.sh check <folder>               type checked
#   scripts/app.sh test <folder>                its Roc tests run
#   scripts/app.sh build <folder> <app bundle>  built for the iOS simulator
#   scripts/app.sh run <folder> [simulator]     built, and opened in a simulator (by default one
#                                               that is on, or else the first iPhone)
#   scripts/app.sh build-mac <folder> <app bundle>  built for this Mac, from Info-mac.plist if it has
#                                               one, signed with Entitlements-mac.plist if it has one;
#                                               its icon is AppIcon.icns, if it has one
#   scripts/app.sh run-mac <folder>             built, and opened on this Mac
#   scripts/app.sh project <folder>             an Xcode project in <folder>/build, for your phone:
#                                               open it, pick your team and press Run (needs XcodeGen);
#                                               with Entitlements.plist and Assets.xcassets (its
#                                               icon, AppIcon) if the app has them
# Needs Xcode, but for new, check, test, and a Mac app on a release with no Swift of its own: that release
# carries the Swift compiled (scripts/ready-mac.sh), and Roc puts the app together. `OPT=speed` builds the app
# optimised and without a debug build's checks (`project` always does so with the Roc half).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
# The platform's main.roc: at the top of a release's package, as Roc has it, and in platform/ here.
if [ -f "$root/RELEASE" ]; then platform="$root/main.roc"; else platform="$root/platform/main.roc"; fi
# Roc unpacks a package's files without their run permission, so each script here is run with bash.
roc() { if [ -n "${ROC:-}" ]; then "$ROC" "$@"; else bash "$root/scripts/roc.sh" "$@"; fi; }

stop() {
    echo "app.sh: $1" >&2
    exit 1
}

# `of_release name`: what this release's RELEASE file says of `name` (version, ui, view).
of_release() { sed -n "s/^$1 //p" "$root/RELEASE"; }

# `one_release main.roc`: stops unless an app on a release takes the ui and view of that same release:
# the Swift here draws what they send.
one_release() {
    local part
    [ -f "$root/RELEASE" ] || return 0
    for part in ui view; do
        # An app that has no use for a part need not name it.
        grep -qE "(^|[^a-z_])$part: *\"" "$1" || continue
        grep -qF "\"$(of_release $part)\"" "$1" ||
            stop "$1 takes $part from another release than its platform's, $(of_release version). Put all three on one: roc-swiftui upgrade"
    done
}

# `folder_of path`: the app's folder, whole.
folder_of() {
    [ -f "$1/main.roc" ] || stop "$1 has no main.roc"
    [ -f "$1/Info.plist" ] || stop "$1 has no Info.plist"
    one_release "$1/main.roc"
    (cd "$1" && pwd)
}

# `plist folder key`: a value in the Info.plist there.
plist() { /usr/libexec/PlistBuddy -c "Print $2" "$1/Info.plist"; }

# `roc_half folder work opt system`: the app's archive for `system` (ios or mac), the Swift that calls the
# platform's Roc and the Swift of the services it uses, in `work`.
roc_half() {
    roc build --opt="$3" --target=arm64mac --output="$2/mac.a" "$1/main.roc" > /dev/null
    case "$4" in
        ios) bash "$root/packages/view/scripts/ios-archive.sh" "$2/mac.a" "$2/app.a" > /dev/null && rm "$2/mac.a" ;;
        mac) mv "$2/mac.a" "$2/app.a" ;;
    esac
    roc glue "$root/glue/SwiftGlue.roc" "$2" "$platform" > /dev/null
    bash "$root/scripts/services.sh" "$2/app.a" "$2/services"
    bash "$root/scripts/controls.sh" "$2/app.a" "$2/controls"
}

# `own_files folder system`: the app's own Swift files for `system` (ios or mac), one a line. A file
# may be a link, to one two apps share.
own_files() {
    local part
    for part in "$1/$2" "$1/native"; do
        if [ -d "$part" ]; then find "$part" -name '*.swift' | sort; fi
    done
}

# `swift_files folder system work`: every Swift file of an app, one a line: this repository's, with
# the live services in `work`, then its own. An app with slots, or services and views, of its own (Slots.swift,
# Natives.swift) has them in place of the ready-made ones, which have one slot at the top, and none.
swift_files() {
    local own view_swift
    source "$root/packages/view/scripts/host-swift.sh"
    own=$(own_files "$1" "$2")
    printf '%s\n' "${view_swift[@]}" "$3"/services/*.swift "$3"/controls/*.swift "$root"/platform/host/*.swift "$root"/packages/ui/host/*.swift "$root/packages/ui/ready/ReadyClock.swift" "$root/platform/ios/ReadyApp.swift"
    grep -q '/Slots\.swift$' <<< "$own" || echo "$root/packages/ui/ready/ReadySlot.swift"
    grep -q '/Natives\.swift$' <<< "$own" || echo "$root/platform/ios/ReadyNatives.swift"
    if [ -n "$own" ]; then printf '%s\n' "$own"; fi
}

# `template folder`: the template's main.roc, for an app in `folder`: on this release by its addresses
# (the platform's own is PLATFORM_URL: a package cannot hold its own address), or on this checkout by its path.
template() {
    local pf ui view library
    if [ -f "$root/RELEASE" ]; then
        pf=${PLATFORM_URL:?} ui=$(of_release ui) view=$(of_release view)
    else
        # Roc takes a path relative to main.roc.
        library=$(python3 -c 'import os, sys; print(os.path.relpath(sys.argv[1], sys.argv[2]))' "$root" "$(cd "$1" && pwd -P)")
        pf="$library/platform/main.roc" ui="$library/packages/ui/roc/main.roc" view="$library/packages/view/roc/main.roc"
    fi
    PF=$pf UI=$ui VIEW=$view perl -pe 's{"../../platform/main.roc"}{"$ENV{PF}"}; s{"../../packages/ui/roc/main.roc"}{"$ENV{UI}"};
        s{"../../packages/view/roc/main.roc"}{"$ENV{VIEW}"}' "$root/platform/template/main.roc"
}

new() {
    local folder=$1 name=$2 word
    word=$(printf '%s' "$name" | tr -cd '[:alnum:]')
    [ -n "$word" ] || stop "the name needs a letter or a digit"
    [ ! -e "$folder" ] || stop "$folder is there already"
    case "$name" in *[\<\>\&]*) stop "the name cannot hold <, > or &" ;; esac
    mkdir -p "$folder"
    folder="$(cd "$folder" && pwd)"
    template "$folder" > "$folder/main.roc"
    NAME=$name WORD=$word perl -pe 's/Template Name/$ENV{NAME}/; s/TemplateApp/$ENV{WORD}/g' \
        "$root/platform/template/Info.plist" > "$folder/Info.plist"
    echo "build/" > "$folder/.gitignore"
    if [ -f "$root/RELEASE" ]; then
        echo "Made $folder. Next: roc-swiftui run $folder"
    else
        echo "app.sh: made $folder. Next: scripts/app.sh run $folder"
    fi
}

# `compile folder system work binary`: the app's program for `system` (ios or mac), linked
# with the archive and glue that are in `work`. `OPT=speed` has the Swift half
# optimised too.
compile() {
    local folder=$1 system=$2 work=$3 binary=$4 target sdk files=() file c=(-O0) swift=(-D DEBUG)
    case "$system" in
        ios) target=arm64-apple-ios18.0-simulator sdk=iphonesimulator ;;
        mac) target=arm64-apple-macos15.0 sdk=macosx ;;
    esac
    sdk=$(xcrun --sdk "$sdk" --show-sdk-path)
    [ "${OPT:-dev}" = speed ] && c=(-O2) swift=(-O)
    clang -c "${c[@]}" -target "$target" -isysroot "$sdk" -I "$work" "$root/packages/view/runtime/Runtime.c" -o "$work/Runtime.o"
    clang -c "${c[@]}" -target "$target" -isysroot "$sdk" -I "$work" "$root/packages/view/host/ViewDiff.c" -o "$work/ViewDiff.o"
    while IFS= read -r file; do files+=("$file"); done < <(swift_files "$folder" "$system" "$work")
    swiftc -swift-version 6 -parse-as-library -target "$target" -sdk "$sdk" "${swift[@]}" \
        -import-objc-header "$root/platform/host/Bridging.h" -I "$work" -I "$root/packages/view/host" \
        "$work/RocGlue.swift" "${files[@]}" "$work/Runtime.o" "$work/ViewDiff.o" "$work/app.a" \
        -o "$binary" 2> "$work/swiftc.log" || {
        cat "$work/swiftc.log" >&2
        exit 1
    }
}

build() {
    local folder app=$2 work
    folder=$(folder_of "$1")
    work=$(mktemp -d)
    # shellcheck disable=SC2064 # the folder as it is now
    trap "rm -rf '$work'" EXIT
    roc_half "$folder" "$work" "${OPT:-dev}" ios
    rm -rf "$app"
    mkdir -p "$app"
    cp "$folder/Info.plist" "$app/Info.plist"
    /usr/libexec/PlistBuddy -c "Add CFBundleSupportedPlatforms array" \
        -c "Add CFBundleSupportedPlatforms:0 string iPhoneSimulator" "$app/Info.plist"
    compile "$folder" ios "$work" "$app/$(plist "$app" CFBundleExecutable)"
    codesign -s - "$app" 2> /dev/null
}

# `needs_xcode why`: stops unless Xcode is there.
needs_xcode() { xcrun --sdk macosx --show-sdk-path > /dev/null 2>&1 || stop "$1 needs Xcode, from the App Store"; }

# `ready_mac folder work app`: the program and Info.plist of a Mac app in the bundle `app`, by Roc alone, from
# the Swift this release carries. That Swift has every service, so the Info.plist says which ones the app's Roc uses.
ready_mac() {
    local folder=$1 work=$2 app=$3 names archive program address host=mac.roc
    [ "${OPT:-dev}" = speed ] && host=mac-speed.roc
    roc build --opt="${OPT:-dev}" --target=arm64mac --output="$work/app.a" "$folder/main.roc" > /dev/null & archive=$!
    # The same platform, by the address the app has for it, whose Mac app is a program instead of an archive.
    address=$(perl -0ne 'print $1 if /\bplatform\s+"([^"]+)"/' "$folder/main.roc")
    roc build --opt="${OPT:-dev}" --target=arm64mac --replace-dep "$address" "$root/$host" \
        --output="$work/program" "$folder/main.roc" > "$work/program.log" 2>&1 & program=$!
    # An app that does not build says so once.
    if ! wait "$archive"; then
        wait "$program" || true
        exit 1
    fi
    wait "$program" || {
        cat "$work/program.log" >&2
        exit 1
    }
    names=$(bash "$root/scripts/services.sh" names "$work/app.a" | perl -e 'chomp(my @n = <>); print "[", join(",", map { "\"\l$_\"" } @n), "]"')
    plutil -replace RocServices -json "$names" "$app/Contents/Info.plist"
    made_for "$work/program"
    mv "$work/program" "$app/Contents/MacOS/$(plist "$app/Contents" CFBundleExecutable)"
}

# `made_for program`: writes in a program what Roc's linker leaves out: the macOS it needs and the one it is made for,
# as RELEASE has them (the linker says 11.0 for both, and SwiftUI would draw the app as it did then), and an id
# of its own, which macOS asks of a program made for a recent one.
made_for() {
    MACOS=$(of_release macos) perl -MDigest::MD5=md5 -0777 -pi -e '
        sub stop { die "app.sh: the program Roc linked $_[0]\n" }
        my ($needs, $for) = map { my @part = (split(/\./), 0, 0); $part[0] << 16 | $part[1] << 8 | $part[2] } split / /, $ENV{MACOS};
        # A Mach-O file: a header of 32 bytes, then its load commands, each its kind and its length first.
        my ($magic, $count, $length) = unpack "V x12 V V", $_;
        $magic == 0xfeedfacf or stop("is not one for a Mac");
        my ($at, $first, $build, $id) = (32, length);
        for my $command (1 .. $count) {
            my ($kind, $size) = unpack "V V", substr $_, $at, 8;
            $build = $at if $kind == 0x32;
            $id = 1 if $kind == 0x1b;
            if ($kind == 0x19) {
                # A segment: its sections say where the code starts, so where the commands must end.
                for my $section (0 .. unpack("V", substr $_, $at + 64, 4) - 1) {
                    my $offset = unpack "V", substr $_, $at + 72 + 80 * $section + 48, 4;
                    $first = $offset if $offset && $offset < $first;
                }
            }
            $at += $size;
        }
        defined $build or stop("does not say its macOS");
        substr($_, $build + 12, 8) = pack "V V", $needs, $for;
        unless ($id) {
            $at + 24 <= $first && substr($_, $at, 24) !~ /[^\0]/ or stop("has no room for its id");
            my $own = md5($_);
            substr($_, $at, 24) = pack("V V", 0x1b, 24) . $own;
            substr($_, 16, 8) = pack "V V", $count + 1, $length + 24;
        }' "$1"
}

build_mac() {
    local folder app=$2 work info sign=()
    folder=$(folder_of "$1")
    info="$folder/Info.plist"
    [ -f "$folder/Info-mac.plist" ] && info="$folder/Info-mac.plist"
    [ -f "$folder/Entitlements-mac.plist" ] && sign=(--entitlements "$folder/Entitlements-mac.plist")
    work=$(mktemp -d)
    # shellcheck disable=SC2064 # the folder as it is now
    trap "rm -rf '$work'" EXIT
    rm -rf "$app"
    mkdir -p "$app/Contents/MacOS"
    cp "$info" "$app/Contents/Info.plist"
    if [ -f "$folder/AppIcon.icns" ]; then
        mkdir -p "$app/Contents/Resources"
        cp "$folder/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
        plutil -replace CFBundleIconFile -string AppIcon "$app/Contents/Info.plist"
    fi
    if [ -f "$root/mac.roc" ] && [ -z "$(own_files "$folder" mac)" ]; then
        ready_mac "$folder" "$work" "$app"
    else
        needs_xcode "a Mac app with Swift of its own, or on a checkout"
        roc_half "$folder" "$work" "${OPT:-dev}" mac
        compile "$folder" mac "$work" "$app/Contents/MacOS/$(plist "$app/Contents" CFBundleExecutable)"
    fi
    # Signed for this Mac alone: enough to run it here.
    codesign --force -s - ${sign[@]+"${sign[@]}"} "$app" 2> /dev/null
}

run_mac() {
    local folder
    folder=$(folder_of "$1")
    build_mac "$folder" "$folder/build/mac.app"
    open -n "$folder/build/mac.app"
}

# The simulator to run on: one that is on, or else the first iPhone.
simulator() {
    xcrun simctl list devices available --json | python3 -c '
import json, sys
phones = [d for of in json.load(sys.stdin)["devices"].values() for d in of if "iPhone" in d["name"]]
on = [d for d in phones if d["state"] == "Booted"]
print((on + phones)[0]["udid"] if phones else "")'
}

# `show simulator`: its window, in this Xcode's app for that: Simulator, or Device Hub from Xcode 27.
show() {
    local xcode app
    xcode=$(xcode-select -p)
    for app in "$xcode/Applications/Simulator.app" "$xcode/../Applications/DeviceHub.app"; do
        if [ -d "$app" ]; then
            open "$app" --args -CurrentDeviceUDID "$1"
            return
        fi
    done
    echo "app.sh: found no app in $xcode to show the simulator: open it yourself" >&2
}

run() {
    local folder device=${2:-}
    folder=$(folder_of "$1")
    [ -n "$device" ] || device=$(simulator)
    [ -n "$device" ] || stop "Xcode has no iPhone simulator: add one in its Settings, under Components"
    build "$folder" "$folder/build/simulator.app"
    xcrun simctl bootstatus "$device" -b > /dev/null
    xcrun simctl install "$device" "$folder/build/simulator.app"
    show "$device"
    xcrun simctl launch --terminate-running-process "$device" "$(plist "$folder" CFBundleIdentifier)"
}

project() {
    local folder name work
    command -v xcodegen > /dev/null || stop "project needs XcodeGen (brew install xcodegen)"
    folder=$(folder_of "$1")
    name=$(plist "$folder" CFBundleExecutable)
    work="$folder/build/ios"
    mkdir -p "$work"
    roc_half "$folder" "$work" speed ios
    {
        cat << YML
name: $name
options: { deploymentTarget: { iOS: "18.0" } }
targets:
  $name:
    type: application
    platform: iOS
    sources:
      - path: "$work/RocGlue.swift"
      - path: "$root/packages/view/runtime/Runtime.c"
      - path: "$root/packages/view/host/ViewDiff.c"
YML
        swift_files "$folder" ios "$work" | sed 's/.*/      - path: "&"/'
        if [ -d "$folder/Assets.xcassets" ]; then echo "      - path: \"$folder/Assets.xcassets\""; fi
        cat << YML
    settings:
      base:
        SWIFT_VERSION: "6.0"
        ARCHS: arm64
        CODE_SIGN_STYLE: Automatic
        PRODUCT_NAME: $name
        PRODUCT_BUNDLE_IDENTIFIER: $(plist "$folder" CFBundleIdentifier)
        INFOPLIST_FILE: "$folder/Info.plist"
        GENERATE_INFOPLIST_FILE: "NO"
        OTHER_SWIFT_FLAGS: -parse-as-library
        SWIFT_OBJC_BRIDGING_HEADER: "$root/platform/host/Bridging.h"
        HEADER_SEARCH_PATHS: ["\"$work\"", "\"$root/packages/view/host\""]
        OTHER_LDFLAGS: ["\"$work/app.a\""]
YML
        if [ -d "$folder/Assets.xcassets/AppIcon.appiconset" ]; then echo "        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon"; fi
        if [ -f "$folder/Entitlements.plist" ]; then echo "        CODE_SIGN_ENTITLEMENTS: \"$folder/Entitlements.plist\""; fi
    } > "$work/project.yml"
    xcodegen generate --spec "$work/project.yml" --quiet
    echo "app.sh: wrote $work/$name.xcodeproj. Run this again after a change to the Roc code."
}

case "${1:-} $#" in
    "new 3") new "$2" "$3" ;;
    "check 2" | "test 2")
        folder=$(folder_of "$2")
        roc "$1" "$folder/main.roc"
        ;;
    "build 3") build "$2" "$3" ;;
    "run 2" | "run 3") run "${@:2}" ;;
    "build-mac 3") build_mac "$2" "$3" ;;
    "run-mac 2") run_mac "$2" ;;
    "project 2") project "$2" ;;
    *)
        sed -n '2,/^set /{/^#/p;}' "$0" | sed 's/^# \{0,1\}//' >&2
        exit 2
        ;;
esac
