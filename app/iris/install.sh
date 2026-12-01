#!/bin/bash
# Installs the RushOps classes and loads the CrunchCo dataset into SCO Community Edition.
set -uo pipefail
echo "== instances =="; iris list 2>&1 | head -10 || true
run() { echo "--- running: $1"; echo "$1" | timeout 900 iris session IRIS -U SC 2>&1 | tail -60; }
run 'write "version: ",$ZVERSION,!'
run 'write "python: ",##class(%SYS.Python).GetPythonVersion(),!'
run 'write "run-test: ",##class(%SYS.Python).Run("x = 40 + 2"),!'
run 'do $system.OBJ.ImportDir("/external/src","*.cls","ck",.err)'
run 'do ##class(RushOps.Setup).Init()' | tee /tmp/rushops-setup.log
if grep -qE 'ERROR #|FAIL ' /tmp/rushops-setup.log; then
  echo 'RushOps setup FAILED (see above)'
  exit 1
fi

run 'do ##class(RushOps.SelfCheck).Run()'
