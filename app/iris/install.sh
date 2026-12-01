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

diag() { echo "--- diag: $1"; echo "$1" | timeout 120 iris session IRIS -U %SYS 2>&1 | tail -60; }
diag 'do ##class(Security.Applications).Get("/api/rushops",.p) zwrite p'
diag 'do ##class(Security.Users).Get("UnknownUser",.u) write "enabled=",u("Enabled"),!'
diag 'do ##class(Security.Roles).Get("RushOpsDemo",.g) zwrite g'
diag 'set req=##class(%Net.HttpRequest).%New() set req.Server="127.0.0.1" set req.Port=52773 set sc=req.Get("/api/rushops/") write "internal52773: ",$GET(req.HttpResponse.StatusLine),! zwrite sc'
