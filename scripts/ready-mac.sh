#!/usr/bin/env bash
# The Mac half of an app, compiled before any app is written, so that Roc alone can put a Mac app together: no Xcode.
#   scripts/ready-mac.sh <folder>
# <folder> is a release's platform package (scripts/release.sh). It gets:
#   targets/arm64mac/host.o   the Swift and C an app needs, every live service among it, with a debug build's checks
#   targets/arm64mac/host-speed.o   the same without them, for OPT=speed
#   targets/macos-sysroot     for Roc's linker, which of macOS's libraries has each function that file calls. Written
#                             here from what a linked app asks of macOS; nothing of Apple's is copied
#   mac.roc                   the platform again, whose Mac app is that file and the app's Roc, linked (main.roc's is
#                             an archive, for Swift compiled with the app)
#   mac-speed.roc             the same with host-speed.o
# Needs Xcode itself; an app built from what it makes does not.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
folder="$(cd "${1:?usage: ready-mac.sh <folder>}" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
target=arm64-apple-macos15.0
sdk=$(xcrun --sdk macosx --show-sdk-path)

roc() { bash "$root/scripts/roc.sh" "$@"; }

roc glue "$root/glue/SwiftGlue.roc" "$work" "$root/platform/main.roc" > /dev/null & glue=$!
# An app to link once, to see what the two halves ask of macOS.
roc build --opt=dev --target=arm64mac --output="$work/app.a" "$root/platform/template/main.roc" > /dev/null & app=$!
wait "$glue"
for file in packages/view/runtime/Runtime packages/view/host/ViewDiff; do
    clang -c -O2 -target "$target" -isysroot "$sdk" -I "$work" "$root/$file.c" -o "$work/$(basename "$file").o"
done
source "$root/packages/view/scripts/host-swift.sh"
bash "$root/scripts/services.sh" ready "$work/ReadyServices.swift"
swift=("${view_swift[@]}" "$root"/platform/{host,live,mac,ios}/*.swift "$root"/packages/ui/{host,ready,controls}/*.swift
    "$work/ReadyServices.swift")
# `half name flags…`: the Swift compiled, and what it asks for of Swift's libraries, as `name`.o and `name`-marks.o.
# It names no library for the linker (`-disable-all-autolinking`): links.s names those there are stubs of.
half() {
    local name=$1 marks
    shift
    swiftc -c -wmo -O "$@" -module-name RocSwiftUIApp -swift-version 6 -parse-as-library -Xfrontend -disable-all-autolinking \
        -target "$target" -sdk "$sdk" -import-objc-header "$root/platform/host/Bridging.h" -I "$work" -I "$root/packages/view/host" \
        "$work/RocGlue.swift" "${swift[@]}" -o "$work/$name.o" 2> "$work/$name.log" || {
        cat "$work/$name.log" >&2
        exit 1
    }
    # Swift marks each library it was compiled against with a symbol, there to make a linker load it. links.s has them.
    marks=$(nm -u "$work/$name.o" | grep -F '__swift_FORCE_LOAD_$_' || true)
    {
        echo '.section __TEXT,__const'
        while IFS= read -r mark; do
            [ -z "$mark" ] || printf '.private_extern "%s"\n"%s": .byte 0\n' "$mark" "$mark"
        done <<< "$marks"
    } > "$work/$name-marks.s"
    clang -c -target "$target" "$work/$name-marks.s" -o "$work/$name-marks.o"
}
half host -D DEBUG & checked=$!
half host-speed & fast=$!
wait "$checked"
wait "$fast"
shared=("$work/Runtime.o" "$work/ViewDiff.o")

# Linked by Xcode's linker, the app says which library each symbol came from.
# A symbol can come from a library that only SwiftUI imports (`Symbols`), so its own are offered too; those not used go.
# Not `SwiftUICore`, which only SwiftUI may link to.
interfaces=("$sdk"/System/Library/Frameworks/{SwiftUI,SwiftUICore}.framework/Modules/*.swiftmodule/arm64e-apple-macos.swiftinterface)
imported=$(cat "${swift[@]}" "${interfaces[@]}" | sed -nE 's/^(@[a-z_]+ )?(public )?import ([A-Za-z]+)$/\3/p' | sort -u | grep -vx SwiftUICore)
frameworks=()
for name in $imported; do
    if [ -d "$sdk/System/Library/Frameworks/$name.framework" ]; then frameworks+=(-framework "$name"); fi
done
wait "$app"
libraries=()
for file in "$sdk"/usr/lib/swift/libswift*.tbd; do
    file=$(basename "$file" .tbd)
    libraries+=("-l${file#lib}")
done
for name in host host-speed; do
    swiftc -target "$target" -sdk "$sdk" "$work/$name.o" "${shared[@]}" "$work/$name-marks.o" "$work/app.a" "${frameworks[@]}" "${libraries[@]}" \
        -Xlinker -dead_strip_dylibs -o "$work/linked" 2> "$work/link.log" || {
        cat "$work/link.log" >&2
        exit 1
    }
    # The stubs are for both.
    xcrun dyld_info -imports "$work/linked" >> "$work/imports"
    otool -L "$work/linked" >> "$work/libraries"
done

mkdir -p "$folder/targets/arm64mac"
SYSROOT="$folder/targets/macos-sysroot" perl - "$work/imports" "$work/libraries" > "$work/links.s" <<'PERL'
use strict;
use warnings;
use File::Basename;
use File::Path;
# What Roc's own code may call: an app that does sums calls more of these than the one linked here, and LLVM,
# when it optimises, makes some of them of loops.
my @c = (qw(dyld_stub_binder _abort _bcmp _bzero _memccpy _memchr _memcmp _memcpy _memmove _memset _memset_pattern4
        _memset_pattern8 _memset_pattern16 _strlen ___sincos_stret ___sincosf_stret),
    map { ("_$_", "_${_}f") } qw(acos asin atan atan2 cbrt ceil cos cosh exp exp2 fabs floor fma fmod log log10 log2 pow
        rint round sin sinh sqrt tan tanh trunc));
my ($imports, $libraries) = @ARGV;
my (%at, %has);
open my $in, '<', $libraries or die $!;
while (<$in>) {
    next unless m{^\t(\S+) \(};
    my $path = $1;
    # As dyld_info names it.
    (my $name = basename($path)) =~ s/(\.[A-Z])?\.dylib$//;
    $at{$name} = $path;
}
open $in, '<', $imports or die $!;
while (<$in>) { $has{$2}{$1} = 1 if /^\s+0x\w+\s+(\S+).*\(from ([^)]+)\)/ }
$has{libSystem}{$_} = 1 for @c;
for my $name (sort keys %has) {
    my $path = $at{$name} or die "ready-mac.sh: no path for $name\n";
    my $framework = $path =~ m{\.framework/};
    my $file = $framework ? "System/Library/Frameworks/$name.framework/$name.tbd" : "usr/lib/$name.tbd";
    $file = "$ENV{SYSROOT}/$file";
    mkpath(dirname($file));
    open my $out, '>', $file or die $!;
    print $out "--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-macos ]\ninstall-name: '$path'\nexports:\n",
        "  - targets: [ arm64-macos ]\n    symbols: [ ", join(', ', map { "'$_'" } sort keys %{$has{$name}}), " ]\n...\n";
    (my $short = $name) =~ s/^lib//;
    print $framework ? ".linker_option \"-framework\", \"$name\"\n" : ".linker_option \"-l$short\"\n";
}
PERL
clang -c -target "$target" "$work/links.s" -o "$work/links.o"
# `if #available` calls a function of clang's own, which goes with it.
for name in host host-speed; do
    xcrun ld -r -arch arm64 -platform_version macos 15.0 15.0 "$work/$name.o" "${shared[@]}" "$work/$name-marks.o" "$work/links.o" \
        "$(dirname "$(clang -print-libgcc-file-name)")/libclang_rt.osx.a" -o "$folder/targets/arm64mac/$name.o"
done

# `platform_of name file`: main.roc's platform in `file`, its Mac app that host and the app's Roc.
platform_of() {
    HOST=$1 perl -0pe 's/(\ttargets: \{\n).*?\n\t\}\n/$1\t\tinputs_dir: "targets\/",\n\t\tarm64mac: { inputs: ["$ENV{HOST}.o", app] },\n\t}\n/s or die "no targets"' \
        "$folder/main.roc" > "$folder/$2"
}
platform_of host mac.roc
platform_of host-speed mac-speed.roc
# What Roc's linker cannot be told: the macOS an app needs, and the one it is made for, by which SwiftUI picks its look.
echo "macos 15.0 $(xcrun --sdk macosx --show-sdk-version)" >> "$folder/RELEASE"
