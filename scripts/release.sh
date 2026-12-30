#!/usr/bin/env bash
# A release: three Roc packages, `view`, `ui` and `platform` (which carries the Swift, the glue and the scripts
# an app is built with), and the `roc-swiftui` command. An app names the packages by address, and Roc checks each
# against the hash in it.
#   scripts/release.sh prepare <version>   the changelogs' Unreleased becomes <version>: commit that and push it
#   scripts/release.sh make <version>      the release's files, in build/release/<version>
#   scripts/release.sh publish             the version the changelogs name, made and put on GitHub
# One version for all: Roc's rule is 0.X.Y, where a change that breaks an app moves X and any other Y.
# `RELEASE_URL` is where the files will be (by default this version's page on GitHub).
set -euo pipefail
cd "$(dirname "$0")/.."
repo=michaelglass/roc-swiftui
changelogs=(platform/CHANGELOG.md packages/ui/CHANGELOG.md packages/view/CHANGELOG.md glue/CHANGELOG.md)

stop() {
    echo "release.sh: $1" >&2
    exit 1
}

a_version() { [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || stop "$1 is not a version: X.Y.Z"; }

prepare() {
    a_version "$1"
    local file
    for file in "${changelogs[@]}"; do
        grep -qx '## Unreleased' "$file" || stop "$file has no Unreleased part"
        ! grep -qx "## $1" "$file" || stop "$file has $1 already"
    done
    VERSION=$1 perl -pi -e 's/^## Unreleased$/## Unreleased\n\n## $ENV{VERSION}/' "${changelogs[@]}"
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
    here=$PWD out=$PWD/build/release/$1 work=$(mktemp -d)
    # shellcheck disable=SC2064 # the folder as it is now
    trap "rm -rf '$work'" EXIT
    local -x XDG_CACHE_HOME="$work/cache"
    rm -rf "$out"
    mkdir -p "$out"

    cp -R packages/view/roc "$work/view"
    cp LICENSE "$work/view/"
    view=$(bundle view "$work/view") || exit 1
    view=$url/$view

    cp -R packages/ui/roc "$work/ui"
    cp -R LICENSE LICENSES "$work/ui/"
    VIEW=$view perl -pi -e 's{"../../view/roc/main.roc"}{"$ENV{VIEW}"}' "$work/ui/main.roc"
    ui=$(bundle ui "$work/ui") || exit 1
    ui=$url/$ui

    # Roc has a package's main.roc and its modules at the top. The rest is where it is in this repository.
    local p="$work/platform"
    mkdir -p "$p/platform" "$p/packages/ui" "$p/packages/view" "$p/glue" "$p/scripts" "$p/roc"
    cp platform/*.roc "$p/"
    VIEW=$view perl -pi -e 's{"../packages/view/roc/main.roc"}{"$ENV{VIEW}"}' "$p/main.roc"
    cp -R platform/host platform/ios platform/live platform/template "$p/platform/"
    cp -R packages/ui/host packages/ui/uitest "$p/packages/ui/"
    cp -R packages/view/host packages/view/runtime packages/view/scripts "$p/packages/view/"
    cp glue/SwiftGlue.roc "$p/glue/"
    cp scripts/app.sh scripts/roc.sh scripts/services.sh "$p/scripts/"
    cp roc/NIGHTLY "$p/roc/"
    cp -R LICENSE LICENSES "$p/"
    printf 'version %s\nui %s\nview %s\n' "$version" "$ui" "$view" > "$p/RELEASE"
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

# `far_enough version`: stops if Roc finds that the packages changed more since the last release than
# `version` says.
far_enough() {
    local last part old
    last=$(gh release list -R "$repo" --exclude-pre-releases --limit 1 --json tagName -q '.[].tagName')
    if [ -z "$last" ]; then
        echo "release.sh: the first release: nothing to compare" >&2
        return
    fi
    for part in view ui platform; do
        old=$(gh release view "$last" -R "$repo" --json assets -q ".assets[].url | select(contains(\"/$part-\"))")
        mkdir "$work/new-$part"
        tar -xf "$out/$part"-*.tar.zst -C "$work/new-$part"
        bash scripts/roc.sh bump --old "$old" --old-version "$last" --expect "$1" "$work/new-$part/main.roc" >&2 ||
            stop "$1 is too small a step from $last for $part, or Roc could not compare them"
    done
}

publish() {
    local version commit file
    version=$(perl -ne 'if (/^## (\d+\.\d+\.\d+)$/) { print $1; exit }' "${changelogs[0]}")
    [ -n "$version" ] || stop "the changelogs name no version: scripts/release.sh prepare <version>"
    for file in "${changelogs[@]}"; do
        grep -qx "## $version" "$file" || stop "$file does not name $version"
        [ -z "$(changes "$file" Unreleased | tr -d '[:space:]')" ] || stop "$file has changes under Unreleased"
    done
    # What is released is what is on GitHub's main, whole.
    commit=$(gh api "repos/$repo/commits/main" -q .sha)
    [ -z "$(jj diff --from "$commit" --name-only)" ] || stop "these files differ from GitHub's main"
    ! gh release view "$version" -R "$repo" > /dev/null 2>&1 || stop "$version is out already"
    make "$version"
    far_enough "$version"
    gh release create "$version" -R "$repo" --target "$commit" --title "$version" --notes-file "$out/notes.md" "$out/roc-swiftui" "$out"/*.tar.zst
}

case "${1:-} $#" in
    "prepare 2") prepare "$2" ;;
    "make 2") make "$2" ;;
    "publish 1") publish ;;
    *)
        sed -n '2,/^set /{/^#/p;}' "$0" | sed 's/^# \{0,1\}//' >&2
        exit 2
        ;;
esac
