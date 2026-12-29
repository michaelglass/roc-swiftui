#!/usr/bin/env bash
# Jobs and requests, through the search example: a fake web, then real requests to a server of the
# test's own on this Mac.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
port=$(mktemp)
python3 "$here/server.py" "$port" &
server=$!
trap 'kill "$server"; rm -f "$port"' EXIT
for _ in $(seq 100); do [ -s "$port" ] && break; sleep 0.05; done
SERVER="http://127.0.0.1:$(cat "$port")" "$here/../harness.sh" search LiveHttp.swift
