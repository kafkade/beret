#!/usr/bin/env bash
# Self-hosted Mac only (docs/ci-self-hosted-mac.md). Waits while another `xcodebuild test`
# runs on this Mac: test runs share testmanagerd, and concurrent ones fail each other.
# Gives up after WAIT_MINUTES (default 30) with a warning instead of holding the job.
set -euo pipefail

limit=$(( $(date +%s) + ${WAIT_MINUTES:-30} * 60 ))

busy() {
  ps -axo command= | grep -E '(^|/)xcodebuild .*[[:space:]]test(-without-building)?([[:space:]]|$)' \
    | grep -v grep >/dev/null
}

while busy; do
  if (( $(date +%s) >= limit )); then
    echo "::warning::Another xcodebuild test is still running; continuing anyway."
    exit 0
  fi
  echo "Waiting for another xcodebuild test to finish…"
  sleep 20
done
