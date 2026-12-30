# The `roc-swiftui` command, which each release carries: `scripts/release.sh` writes the lines before
# this one (its version, its Roc, its three addresses, and scripts/roc-install.sh).
# An app's main.roc says which release it is on, and that release's own scripts and Swift build it,
# so one `roc-swiftui` serves apps on any release.

usage() {
    cat >&2 <<USAGE
roc-swiftui $version: iPhone and Mac apps in Roc, drawn by SwiftUI.
  roc-swiftui new <folder> <name>              a new app: a counter, to change into yours
  roc-swiftui check <folder>                   type check it
  roc-swiftui test <folder>                    run its Roc tests
  roc-swiftui run <folder> [simulator]         open it in an iPhone simulator
  roc-swiftui run-mac <folder>                 open it on this Mac
  roc-swiftui build <folder> <app bundle>      build it for the simulator
  roc-swiftui build-mac <folder> <app bundle>  build it for this Mac
  roc-swiftui project <folder>                 make an Xcode project, for your iPhone (needs XcodeGen)
  roc-swiftui upgrade <folder>                 move it to this release, $version
Needs an Apple silicon Mac (macOS 15 or later), and Xcode for iPhone apps and apps with Swift of their own.
USAGE
    exit 2
}

stop() {
    echo "roc-swiftui: $1" >&2
    exit 1
}

# `platform_of main.roc`: the platform it names, an address or a path.
platform_of() { perl -0ne 'print $1 if /\bplatform\s+"([^"]+)"/' "$1"; }

# `library main.roc`: the folder of the release, or of the checkout, the app is on. Roc fetches a
# release, and checks it against the hash in its address.
library() {
    local pf packages name compiler said
    pf=$(platform_of "$1")
    case "$pf" in
        "") stop "$1 names no platform" ;;
        http://* | https://*)
            packages="${XDG_CACHE_HOME:-$HOME/.cache}/roc/packages"
            name=$(basename "$pf" .tar.zst)
            name=${name##*-}
            if [ ! -f "$packages/$name/RELEASE" ]; then
                compiler=$(install_roc "$roc") || exit 1
                # What it says of the app is not asked for here: only the fetch is.
                said=$("$compiler/roc" check "$1" 2>&1) || true
                [ -f "$packages/$name/RELEASE" ] || stop "could not fetch $pf
$said"
            fi
            echo "$packages/$name"
            ;;
        *) (cd "$(dirname "$1")" && cd "$(dirname "$pf")/.." && pwd) || stop "$1 names a platform that is not there: $pf" ;;
    esac
}

# `on main.roc arguments…`: that app's own release does it.
on() {
    local root
    root=$(library "$1") || exit 1
    [ -f "$root/scripts/app.sh" ] || stop "$1 is on a platform that is not roc-swiftui"
    install_roc "$(tr -d '[:space:]' < "$root/roc/NIGHTLY")" > /dev/null
    PLATFORM_URL=$platform exec bash "$root/scripts/app.sh" "${@:2}"
}

case "${1:-} $#" in
    "new 3")
        # An app that is only its header: enough for Roc to fetch this release.
        work=$(mktemp -d)
        printf 'app [program] { pf: platform "%s" }\n\nprogram = {}\n' "$platform" > "$work/main.roc"
        root=$(library "$work/main.roc") || { rm -rf "$work"; exit 1; }
        rm -rf "$work"
        install_roc "$roc" > /dev/null
        PLATFORM_URL=$platform exec bash "$root/scripts/app.sh" "$@"
        ;;
    "check 2" | "test 2" | "run 2" | "run 3" | "run-mac 2" | "build 3" | "build-mac 3" | "project 2")
        [ -f "$2/main.roc" ] || stop "$2 has no main.roc"
        on "$2/main.roc" "$@"
        ;;
    "upgrade 2")
        [ -f "$2/main.roc" ] || stop "$2 has no main.roc"
        case "$(platform_of "$2/main.roc")" in
            http://* | https://*) ;;
            *) stop "$2/main.roc is on a checkout, not a release: write the addresses in yourself:
$platform
$ui
$view" ;;
        esac
        PF=$platform UI=$ui VIEW=$view perl -0pi -e 's/(\bplatform\s+")[^"]+"/$1$ENV{PF}"/; s/(\bui:\s*")[^"]+"/$1$ENV{UI}"/; s/(\bview:\s*")[^"]+"/$1$ENV{VIEW}"/' "$2/main.roc"
        echo "$2 is on roc-swiftui $version. What changed: https://github.com/michaelglass/roc-swiftui/releases"
        ;;
    "version 1" | "--version 1") echo "$version" ;;
    *) usage ;;
esac
