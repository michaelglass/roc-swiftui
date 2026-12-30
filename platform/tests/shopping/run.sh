#!/usr/bin/env bash
# The shopping example, both halves: its server built and run on this Mac with a database of the
# test's own, and its app asking that server.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
roc="${ROC:-$root/scripts/roc.sh}"
example="$root/platform/examples/shopping"
work=$(mktemp -d)
server=
stop() {
    if [ -n "$server" ]; then
        kill "$server" 2> /dev/null || true
        wait "$server" 2> /dev/null || true
        server=
    fi
}
trap 'stop; rm -rf "$work"' EXIT

"$roc" test "$example/shared/main.roc" > /dev/null
echo "ok what they share: its Roc tests"
"$roc" build --opt=dev --output="$work/server" "$example/server/main.roc" > /dev/null
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
url="http://127.0.0.1:$port"

# `start`: the server, once it answers.
start() {
    PORT=$port DB_PATH="$work/shopping.db" "$work/server" > "$work/server.log" 2>&1 &
    server=$!
    for _ in $(seq 100); do
        curl -s -o /dev/null "$url/items" && return
        sleep 0.05
    done
    cat "$work/server.log" >&2
    echo "FAIL the server never answered" >&2
    exit 1
}

# `says what expected curl-arguments…`: the body and status a request gets.
says() {
    local what=$1 expected=$2 got
    shift 2
    got=$(curl -s -w ' %{http_code}' "$@")
    [ "$got" = "$expected" ] || {
        echo "FAIL $what: $got" >&2
        exit 1
    }
    echo "ok $what"
}

start
says "a new list is empty" "[] 200" "$url/items"
says "a blank item is refused" "That is no item 400" -d '{"name":" "}' "$url/items"
says "so is a page there is none of" "No such page 404" "$url/else"
SERVER=$url "$here/../harness.sh" shopping LiveHttp.swift
stop
start
says "the list outlives the server" '["Tea","Käse \"mild\""] 200' "$url/items"
