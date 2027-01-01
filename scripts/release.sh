#!/usr/bin/env bash
# A release: three Roc packages, `view`, `ui` and `platform` (which carries the Swift, the glue and the scripts
# an app is built with), and the `roc-swiftui` command. An app names the packages by address, and Roc checks each
# against the hash in it.
#   scripts/release.sh prepare             the changelogs' Unreleased becomes the next version: commit that and push it
#   scripts/release.sh make <version>      the release's files, in build/release/<version>
#   scripts/release.sh publish             the version the changelogs name, made and put on GitHub
# One version for all, and nobody picks it: it is worked out from what changed since the last release (`next`).
# Roc's rule is 0.X.Y, where a change that breaks an app moves X and any other Y.
# `RELEASE_URL` is where the files will be (by default this version's page on GitHub), and `LATEST_URL` where the
# last release's are.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=michaelglass/roc-swiftui
latest=${LATEST_URL:-https://github.com/$repo/releases/latest/download}
here=$PWD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Roc's cache, for this run alone: packages that are not at their address yet are put in it (`bundle`).
export XDG_CACHE_HOME="$work/cache"
changelogs=(platform/CHANGELOG.md packages/ui/CHANGELOG.md packages/view/CHANGELOG.md glue/CHANGELOG.md)

stop() {
    echo "release.sh: $1" >&2
    exit 1
}

a_version() { [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || stop "$1 is not a version: X.Y.Z"; }

prepare() {
    local file version
    for file in "${changelogs[@]}"; do
        grep -qx '## Unreleased' "$file" || stop "$file has no Unreleased part"
    done
    version=$(next Unreleased) || exit 1
    VERSION=$version perl -pi -e 's/^## Unreleased$/## Unreleased\n\n## $ENV{VERSION}/' "${changelogs[@]}"
    echo "$version"
}

# `changes file version`: what a changelog says of a version.
changes() { VERSION=$2 perl -ne 'if (/^## (.*)$/) { $in = $1 eq $ENV{VERSION}; next } print if $in' "$1"; }

# `bundle name folder`: packs the folder's main.roc and all else in it as a Roc package, and says its file's
# name. Its address ends in its hash, which Roc checks; the name before it is for people.
bundle() {
    local name=$1 folder=$2 files=() file made
    while IFS= read -r file; do files+=("$file"); done < <(cd "$folder" && find . -type f ! -path ./main.roc | sed 's|^\./||' | LC_ALL=C sort)
    ! grep -n '"\.\./' "$folder/main.roc" >&2 || stop "$name still names a package by its path"
    mkdir "$work/$name.out"
    (cd "$folder" && bash "$here/scripts/roc.sh" bundle main.roc "${files[@]}" --output-dir "$work/$name.out" > /dev/null) ||
        stop "could not pack $name"
    made=$(ls "$work/$name.out")
    # The next package names this one by the address it will have. It is not there yet, so Roc is given it as
    # if fetched: its cache goes by hash.
    mkdir -p "$XDG_CACHE_HOME/roc/packages/${made%.tar.zst}"
    tar -xf "$work/$name.out/$made" -C "$XDG_CACHE_HOME/roc/packages/${made%.tar.zst}"
    cp "$work/$name.out/$made" "$XDG_CACHE_HOME/roc/packages/${made%.tar.zst}/$made"
    mv "$work/$name.out/$made" "$out/$name-$made"
    echo "$name-$made"
}

make() {
    a_version "$1"
    local version=$1 url=${RELEASE_URL:-https://github.com/$repo/releases/download/$1} view ui platform
    out=$here/build/release/$1
    rm -rf "$out"
    mkdir -p "$out"

    cp -R packages/view/roc "$work/view"
    cp LICENSE "$work/view/"
    view=$(bundle view "$work/view") || exit 1
    view=$url/$view

    cp -R packages/ui/roc "$work/ui"
    cp -R LICENSE LICENSES "$work/ui/"
    # The Swift that draws it, for a platform other than this one (packages/ui/tests/embed), where it is in this
    # repository.
    mkdir -p "$work/ui/packages/ui" "$work/ui/packages/view" "$work/ui/glue"
    cp -R packages/ui/host packages/ui/ready packages/ui/controls "$work/ui/packages/ui/"
    cp -R packages/view/host packages/view/runtime packages/view/scripts "$work/ui/packages/view/"
    cp glue/SwiftGlue.roc "$work/ui/glue/"
    mkdir "$work/ui/scripts"
    cp scripts/controls.sh "$work/ui/scripts/"
    VIEW=$view perl -pi -e 's{"../../view/roc/main.roc"}{"$ENV{VIEW}"}' "$work/ui/main.roc"
    ui=$(bundle ui "$work/ui") || exit 1
    ui=$url/$ui

    # Roc has a package's main.roc and its modules at the top. The rest is where it is in this repository.
    local p="$work/platform"
    mkdir -p "$p/platform" "$p/packages/ui" "$p/packages/view" "$p/glue" "$p/scripts" "$p/roc"
    cp platform/*.roc "$p/"
    VIEW=$view perl -pi -e 's{"../packages/view/roc/main.roc"}{"$ENV{VIEW}"}' "$p/main.roc"
    cp -R platform/host platform/ios platform/live platform/template "$p/platform/"
    cp -R packages/ui/host packages/ui/ready packages/ui/controls packages/ui/uitest "$p/packages/ui/"
    cp -R packages/view/host packages/view/runtime packages/view/scripts "$p/packages/view/"
    cp glue/SwiftGlue.roc "$p/glue/"
    cp scripts/app.sh scripts/roc.sh scripts/services.sh scripts/controls.sh "$p/scripts/"
    cp roc/NIGHTLY "$p/roc/"
    cp -R LICENSE LICENSES "$p/"
    printf 'version %s\nui %s\nview %s\n' "$version" "$ui" "$view" > "$p/RELEASE"
    bash scripts/ready-mac.sh "$p"
    platform=$(bundle platform "$p") || exit 1
    platform=$url/$platform

    {
        echo '#!/usr/bin/env bash'
        echo 'set -euo pipefail'
        printf '%s=%q\n' version "$version" roc "$(tr -d '[:space:]' < roc/NIGHTLY)" platform "$platform" ui "$ui" view "$view"
        cat scripts/roc-install.sh scripts/roc-swiftui.sh
    } > "$out/roc-swiftui"
    chmod +x "$out/roc-swiftui"

    {
        case "$version" in 0.*) printf 'Alpha: expect breaking changes. Each one moves the middle number.\n\n' ;; esac
        echo "A new app: download \`roc-swiftui\` below and see [Getting started](https://github.com/$repo#getting-started)."
        echo "An app you have: \`roc-swiftui upgrade <folder>\`, or put these in its \`main.roc\`:"
        printf '\n```roc\npf: platform "%s",\nui: "%s",\nview: "%s",\n```\n\nRoc: `%s`\n' "$platform" "$ui" "$view" "$(tr -d '[:space:]' < roc/NIGHTLY)"
        local file said
        for file in "${changelogs[@]}"; do
            said=$(changes "$file" "$version")
            if [ -n "${said//[[:space:]]/}" ]; then printf '\n## %s\n%s\n' "$(dirname "$file")" "$said"; fi
        done
    } > "$work/notes.md"
    mv "$work/notes.md" "$out/notes.md"
    echo "$out"
}

# `requires main.roc`: what a platform asks of an app's `program`, less comments and layout.
requires() { perl -0ne 's/#.*//g; if (/\brequires\s*(\{.*?\})\s*exposes\b/s) { $_ = $1; s/\s+//g; print }' "$1"; }

# `size part old`: how far a package moved from the one at the address `old`: major (an app may break), minor or
# patch. Roc compares what a package offers; what the platform asks of an app it leaves out, so that is done here.
size() {
    local part=$1 old=$2 was="$work/was/$1" new="$work/new/$1" said
    mkdir -p "$was" "$new"
    curl -fsSL "$old" -o "$was.tar.zst" || stop "could not fetch $old"
    tar -xf "$was.tar.zst" -C "$was"
    tar -xf "$out/$part"-*.tar.zst -C "$new"
    if [ "$part" = platform ] && [ "$(requires "$was/main.roc")" != "$(requires "$new/main.roc")" ]; then
        echo "release.sh: platform: what an app's program must have changed: major" >&2
        echo major
        return
    fi
    # A Roc that refuses the last release's own code may refuse an app's.
    if ! said=$(bash scripts/roc.sh check "$was/main.roc" 2>&1); then
        echo "release.sh: $part: this Roc refuses the last release's: major" >&2
        echo major
        return
    fi
    said=$(bash scripts/roc.sh bump --old "$old" "$new/main.roc" 2>&1) || stop "Roc could not compare $part:
$said"
    said=$(sed -nE 's/^This is a (MAJOR|MINOR|PATCH) change\.$/\1/p' <<< "$said" | tr '[:upper:]' '[:lower:]')
    [ -n "$said" ] || stop "Roc did not say how far $part moved"
    echo "release.sh: $part: Roc finds a $said change" >&2
    echo "$said"
}

# `next section`: the version that follows the last release: moved as far as the furthest of what Roc finds in each
# package and what the changelogs say under `section` (`feat!:` breaks an app, which Roc cannot see of the Swift).
next() {
    local command="$work/last" status last part sizes="" said x y z
    said=$(for part in "${changelogs[@]}"; do changes "$part" "$1"; done)
    grep -q '^- ' <<< "$said" || stop "the changelogs say of no change under $1"
    status=$(curl -sSL -o "$command" -w '%{http_code}' "$latest/roc-swiftui") || stop "could not ask for the last release"
    case "$status" in
        200) ;;
        404)
            echo "release.sh: the first release" >&2
            echo 0.1.0
            return
            ;;
        *) stop "asking for the last release answered $status" ;;
    esac
    last=$(sed -n 's/^version=//p' "$command")
    a_version "$last"
    IFS=. read -r x y z <<< "$last"
    # Roc reads a package's version in its address, so the trial has the smallest step's.
    make "$x.$y.$((z + 1))" > /dev/null
    for part in view ui platform; do
        sizes+=" $(size "$part" "$(sed -n "s/^$part=//p" "$command")")" || exit 1
    done
    if grep -qE '^- [a-z]+(\([^)]*\))?!:' <<< "$said"; then sizes+=" major"; fi
    if grep -qE '^- feat(\([^)]*\))?:' <<< "$said"; then sizes+=" minor"; fi
    case "$x $sizes" in
        "0 "*major*) echo "0.$((y + 1)).0" ;;
        "0 "*) echo "0.$y.$((z + 1))" ;;
        *major*) echo "$((x + 1)).0.0" ;;
        *minor*) echo "$x.$((y + 1)).0" ;;
        *) echo "$x.$y.$((z + 1))" ;;
    esac
}

publish() {
    local version commit file due
    version=$(perl -ne 'if (/^## (\d+\.\d+\.\d+)$/) { print $1; exit }' "${changelogs[0]}")
    [ -n "$version" ] || stop "the changelogs name no version: scripts/release.sh prepare"
    for file in "${changelogs[@]}"; do
        grep -qx "## $version" "$file" || stop "$file does not name $version"
        [ -z "$(changes "$file" Unreleased | tr -d '[:space:]')" ] || stop "$file has changes under Unreleased"
    done
    # What is released is what is on GitHub's main, whole.
    commit=$(gh api "repos/$repo/commits/main" -q .sha)
    [ -z "$(jj diff --from "$commit" --name-only)" ] || stop "these files differ from GitHub's main"
    ! gh release view "$version" -R "$repo" > /dev/null 2>&1 || stop "$version is out already"
    due=$(next "$version") || exit 1
    [ "$version" = "$due" ] || stop "the changelogs name $version, but what changed makes it $due"
    make "$version"
    gh release create "$version" -R "$repo" --target "$commit" --title "$version" --notes-file "$out/notes.md" "$out/roc-swiftui" "$out"/*.tar.zst
}

case "${1:-} $#" in
    "prepare 1") prepare ;;
    "make 2") make "$2" ;;
    "publish 1") publish ;;
    *)
        sed -n '2,/^set /{/^#/p;}' "$0" | sed 's/^# \{0,1\}//' >&2
        exit 2
        ;;
esac
