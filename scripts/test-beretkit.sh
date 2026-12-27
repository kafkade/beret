#!/usr/bin/env bash
# Runs the BeretKit tests on this Mac. Run build-beretkit.sh first (with probes).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../apple/BeretKit"
# A panic disables the core for the rest of the process, so the panic tests run
# last, in their own pass.
swift test --skip BeretCorePanicTests
swift test --filter BeretCorePanicTests
