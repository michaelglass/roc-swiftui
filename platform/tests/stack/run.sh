#!/usr/bin/env bash
# A debug build's stack budget, on Roc's thread and a background one: kept, passed, and run right through.
set -euo pipefail
"$(cd "$(dirname "$0")" && pwd)/../harness.sh" stack
