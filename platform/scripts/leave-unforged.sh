#!/usr/bin/env bash
# Fails when an app on the generic platform makes the permission only a host's answer gives: an
# `AddressBook.Asker` or `AddressBook.Reader`, or a `Notifications.Asker` or
# `Notifications.Scheduler`. All are opaque, so only the platform's own modules
# make them, from the host's words, and Roc has no package-private, so the functions that do are
# public. This check keeps apps to the answers. The functions are the ones whose doc comment
# starts "Tests and the platform only" in the platform's modules (platform/*.roc, main.roc
# aside), read from there each run: `AddressBook.access_of`, `AddressBook.read_of` and the fake
# host `FakeHost.answered`. It is a lint: it reads text, and Roc itself would let an app call them.
#   platform/scripts/leave-unforged.sh [directory…]   (default platform/examples)
#   platform/scripts/leave-unforged.sh --names        (the functions refused, one a line)
# Every .roc file under each directory is read, each line with its string and character literals
# blanked and its comment dropped. Allowed only inside a top-level `expect` (a one-line `expect`'s
# own line, or an `expect {` block's lines through its closing `}` at the start of a line): a
# name of those functions, called or not (`forge = AddressBook.access_of` too), and a method
# call of one (`x.access_of(…)`). An indented line after a one-line `expect` is not inside it:
# Roc reads it as a definition of its own. Refused anywhere: an import of the platform's module
# other than exactly `import pf.<Module>` (an alias or an exposing list would hide the name); and
# a type definition whose body names a module that holds a refused function bare, not followed by
# a dot (`Book : AddressBook` makes an alias whose functions `Book.access_of` reaches; a type is
# still named in full, `AddressBook.Reader`, and a `Service` tag of the same name is a value).
set -euo pipefail
platform="$(cd "$(dirname "$0")/.." && pwd)"

names=$(
    for module in "$platform"/*.roc; do
        name=$(basename "$module" .roc)
        [ "$name" = main ] && continue
        awk -v module="$name" '
            /^[ \t]*## Tests and the platform only/ { marked = 1; next }
            marked && /^[ \t]*##/ { next }
            marked && match($0, /^[ \t]*[a-z_][a-z0-9_]*[ \t]*:/) {
                word = substr($0, RSTART, RLENGTH)
                gsub(/[ \t:]/, "", word)
                print module "." word
            }
            { marked = 0 }
        ' "$module"
    done
)
modules=$(for module in "$platform"/*.roc; do basename "$module" .roc; done | grep -vx main)

if [ "${1:-}" = "--names" ]; then
    printf '%s\n' "$names"
    exit 0
fi
if [ -z "$names" ]; then
    echo "leave-unforged: no function in platform/*.roc is marked \"Tests and the platform only\"" >&2
    exit 1
fi

status=0
dirs=("$@")
[ "${#dirs[@]}" -eq 0 ] && dirs=("$platform/examples")
while IFS= read -r file; do
    awk -v file="$file" -v names="$(tr '\n' ' ' <<< "$names")" -v modules="$(tr '\n' ' ' <<< "$modules")" '
        BEGIN {
            count = split(names, refused, " ")
            module_count = split(modules, platform_modules, " ")
            # The modules that hold a refused function: their bare name is refused too.
            for (i = 1; i <= count; i++) {
                holder = refused[i]
                sub(/\..*$/, "", holder)
                holders[holder] = 1
            }
        }
        function refuse(why) {
            print file ":" NR ": " why ": " $0
            bad = 1
        }
        {
            line = $0
            gsub(/"([^"\\]|\\.)*"/, "\"\"", line)
            gsub(/\047([^\047\\]|\\.)*\047/, "\047\047", line)
            sub(/#.*/, "", line)
            # Inside an expect: the line of a one-line expect, or the lines of an expect block through
            # the `}` that closes it at the start of a line.
            # The body of a block is indented, so a line at the start of a line other than its brace
            # is past the block, however the brace was placed.
            if (block && line ~ /^[^ \t}]/) block = 0
            if (block) {
                testing = 1
                if (line ~ /^}/) block = 0
            } else if (line ~ /^expect([^A-Za-z0-9_]|$)/) {
                testing = 1
                if (line ~ /\{[ \t]*$/) block = 1
            } else {
                testing = 0
            }
            # A type definition: a capitalised name (with any arguments), then `:` or `:=`.
            if (match(line, /^[ \t]*[A-Z][A-Za-z0-9_]*(\([^)]*\))?[ \t]*:=?[ \t]/)) {
                body = substr(line, RLENGTH + 1)
                for (holder in holders) {
                    if (body ~ ("(^|[^A-Za-z0-9_.])" holder "([^A-Za-z0-9_.]|$)")) {
                        refuse("makes an alias of " holder)
                    }
                }
            }
            for (i = 1; i <= module_count; i++) {
                m = platform_modules[i]
                if (line ~ ("^[ \t]*import[ \t]+pf\\." m "([^A-Za-z0-9_]|$)") && line !~ ("^[ \t]*import[ \t]+pf\\." m "[ \t]*$")) {
                    refuse("imports pf." m " other than as itself")
                }
            }
            if (!testing) {
                for (i = 1; i <= count; i++) {
                    pattern = refused[i]
                    gsub(/\./, "\\.", pattern)
                    if (line ~ ("(^|[^A-Za-z0-9_.])" pattern "([^A-Za-z0-9_]|$)")) {
                        refuse("names " refused[i] " outside an expect")
                    }
                    # A method call: `.name(` after a value, not after the name of a module
                    # (`MyBook.access_of(` is a function of another module).
                    method = refused[i]
                    sub(/^[^.]*\./, "", method)
                    calls = line
                    gsub("(^|[^A-Za-z0-9_.])[A-Z][A-Za-z0-9_]*\\." method, " ", calls)
                    if (calls ~ ("\\." method "[ \t]*\\(")) {
                        refuse("calls " method " as a method outside an expect")
                    }
                }
            }
        }
        END { exit bad }
    ' "$file" || status=1
done < <(find "${dirs[@]}" -name '*.roc' -type f | sort)
if [ "$status" -ne 0 ]; then
    echo "leave-unforged: an app gets an Asker, a Reader or a Scheduler only in an answer; the functions above are the platform's and its tests'" >&2
fi
exit "$status"
