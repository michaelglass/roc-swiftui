#!/usr/bin/env bash
# Background work, through its example: taps go on meanwhile, and nothing leaks.
exec "$(dirname "$0")/../harness.sh" primes
