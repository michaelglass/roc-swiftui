# Sourced by the tests that run an example on an iOS simulator made for the run (picker-sim,
# reminders-sim, swipe-sim, swipe-down-sim, screen-sim, gallery-sim), after `set -euo pipefail` and with $here, the test's folder. It never
# touches a simulator it did not make, and deletes that one at the end, unless SIM_DEVICE names one that is on:
# then the test runs on it and leaves it, but for the app, which it installs anew. A busy Mac takes minutes to start one.
platform="$(cd "$here/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
work=$(mktemp -d)
device=""
cleanup() {
    if [ -n "$device" ] && [ -z "${SIM_DEVICE:-}" ]; then
        xcrun simctl shutdown "$device" > /dev/null 2>&1 || true
        xcrun simctl delete "$device" > /dev/null 2>&1 || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT

# `sim_project app file…`: the archive and glue of `app` (its main.roc, from platform/), and an Xcode
# project of them from the test's project.yml, what they all share (sim.yml) and its own `file`s.
sim_project() {
    local app=$1 view="$root/packages/view" roc="${ROC:-$root/scripts/roc.sh}" file
    shift
    "$roc" build --opt=dev --target=arm64mac --output="$work/mac.a" "$platform/$app" > /dev/null
    "$view/scripts/ios-archive.sh" "$work/mac.a" "$work/app.a" > /dev/null
    "$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
    "$root/scripts/services.sh" "$work/app.a" "$work/services"
    "$root/scripts/controls.sh" "$work/app.a" "$work/controls"
    cp "$view/runtime/Runtime.c" "$work/Runtime.c"
    mkdir "$work/project"
    for file in "$@"; do cp "$here/$file" "$work/project/"; done
    for file in "$here/project.yml" "$platform/tests/sim.yml"; do
        sed -e "s|WORK|$work|g" -e "s|ROOT|$root|g" "$file" > "$work/project/$(basename "$file")"
    done
    xcodegen generate --spec "$work/project/project.yml" --quiet
}

# `sim_build scheme`: the project's scheme built for a new simulator, `device`, which starts
# meanwhile and is up when this returns.
sim_build() {
    if [ -n "${SIM_DEVICE:-}" ]; then
        device=$SIM_DEVICE
        # Its permissions and what it kept go with it.
        local bundle
        bundle=$(perl -ne 'print $1 and exit if /PRODUCT_BUNDLE_IDENTIFIER: "?([\w.-]+)/' "$work/project/project.yml")
        [ -z "$bundle" ] || xcrun simctl uninstall "$device" "$bundle"
    else
        device=$(xcrun simctl create "View platform $1" "iPhone Air")
        # A busy Mac can be too slow to start one ("launchd failed to respond"); it is up a try later.
        local tries=1
        until xcrun simctl boot "$device"; do
            if [ "$tries" -ge 5 ]; then exit 1; fi
            tries=$((tries + 1))
            sleep 20
        done
    fi
    build=(-project "$work/project/$1.xcodeproj" -scheme "$1" -destination "id=$device" -derivedDataPath "$work/derived")
    xcodebuild build-for-testing "${build[@]}" > "$work/build.log" 2>&1 || {
        grep -E "error|warning: .*\.swift" "$work/build.log" >&2 || tail -40 "$work/build.log" >&2
        exit 1
    }
    xcrun simctl bootstatus "$device" -b > /dev/null
}

# `sim_test [xcodebuild's own arguments]`: the UI tests, on the app as built.
sim_test() { xcodebuild test-without-building "${build[@]}" "$@"; }
