# `install_roc tag`: the Roc compiler of that nightly, under $ROC_NIGHTLY_HOME (default
# ~/.local/share/roc-nightly), unless it is there already. For roc/bump.sh and the `roc-swiftui`
# command (scripts/roc-swiftui.sh), which a release carries this file inside of.

# `fetch_roc tag asset folder`: unpacks one file of a nightly into `folder` and says where.
fetch_roc() {
    local tag=$1 asset=$2 folder=$3 work
    local name=${asset%.tar.gz}
    if [ ! -d "$folder/$name" ]; then
        mkdir -p "$folder"
        work=$(mktemp -d "$folder/.fetch.XXXXXX")
        echo "Downloading Roc: $asset" >&2
        # Unpacked aside and moved whole, so a download that stops halfway is not taken for Roc.
        if ! curl -fsSL "https://github.com/roc-lang/nightlies/releases/download/$tag/$asset" -o "$work/$asset" ||
            ! tar -xzf "$work/$asset" -C "$work" || ! mv "$work/$name" "$folder/$name"; then
            rm -rf "$work"
            echo "could not install $asset" >&2
            return 1
        fi
        rm -rf "$work"
    fi
    echo "$folder/$name"
}

install_roc() {
    local home=${ROC_NIGHTLY_HOME:-$HOME/.local/share/roc-nightly}
    fetch_roc "$1" "roc_nightly-macos_apple_silicon-${1#nightly-}.tar.gz" "$home/dl"
}
