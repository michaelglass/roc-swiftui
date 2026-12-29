#!/usr/bin/env bash
# Background work, sharing the model with the turns that change it, in the code an app ships.
export OPT=speed
exec "$(dirname "$0")/../harness.sh" background-stress
