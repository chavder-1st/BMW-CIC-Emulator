#!/bin/sh
set -eu
dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec python3 -IB "$dir/run_lab.py" --desktop "$dir/chavder-cic" --lab "${1:-$dir/CIC-Lab}"
