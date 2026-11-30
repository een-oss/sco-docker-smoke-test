#!/bin/bash
# Installs the RushOps classes and loads the CrunchCo dataset into SCO Community Edition.
set -uo pipefail
echo "== iris instances =="
iris list 2>&1 | head -20 || true
run() { echo "--- running: $1"; echo "$1" | timeout 900 iris session IRIS -U SC 2>&1 | tail -60; }
run 'do $system.OBJ.ImportDir("/external/src","*.cls","ck",.err)'
run 'do ##class(RushOps.Setup).Init()'
