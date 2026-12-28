#!/usr/bin/env bash
# Local CI for purity. No remote CI: this run is the verification artifact.
set -euo pipefail
cd "$(dirname "$0")/.."

blood check purity
blood test purity
blood lint purity
blood build purity.main -o .blood/purity

expect() { # expect <exit> <dir>
    local want=$1 dir=$2
    set +e
    .blood/purity "$dir" >/dev/null
    local got=$?
    set -e
    if [ "$got" -ne "$want" ]; then
        echo "FAIL $dir: expected exit $want, got $got" >&2
        .blood/purity "$dir" || true
        exit 1
    fi
    echo "ok   $dir (exit $got)"
}

expect 0 .
expect 0 fixtures/clean
expect 0 fixtures/clean-ffi
expect 0 fixtures/clean-ws
expect 0 fixtures/clean-ws-glob
expect 0 fixtures/clean-exempt
expect 1 fixtures/violating/r1-source
expect 1 fixtures/violating/r1-exempt
expect 1 fixtures/violating/r2-url
expect 1 fixtures/violating/r2-path
expect 1 fixtures/violating/r3-lock
expect 1 fixtures/violating/r4-ffi
expect 1 fixtures/violating/r4-source
expect 2 fixtures/blocked/no-lock

echo "ok: purity local CI"
