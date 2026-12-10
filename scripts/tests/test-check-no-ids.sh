#!/bin/bash
# Tests scripts/check-no-ids.sh against the fixtures in scripts/tests/fixtures/ids/.
# Run from anywhere: bash scripts/tests/test-check-no-ids.sh
set -u
cd "$(dirname "$0")/../.."
fx=scripts/tests/fixtures/ids
fail=0

# expect <fixture> <exit code> [rule]
expect() {
  local out rc
  out=$(scripts/check-no-ids.sh "$fx/$1" 2>&1); rc=$?
  if [ "$rc" != "$2" ]; then
    echo "FAIL $1: exit $rc, wanted $2"; fail=1
  elif [ -n "${3:-}" ] && ! grep -q ": $3:" <<<"$out"; then
    echo "FAIL $1: rule $3 not reported: $out"; fail=1
  else
    echo "ok   $1"
  fi
}

expect mac-real.txt 1 mac
expect mac-gadget.txt 0
expect uuid.txt 1 uuid
expect ecid.txt 1 hw-id
expect serial.txt 1 hw-id
expect serial-console.txt 0
expect home.txt 1 home-path
expect home-url.txt 1 home-path
expect home-pathvar.txt 1 home-path
expect home-host.txt 1 home-path
expect home-dash.txt 1 home-path
expect home-crate.txt 0
expect serial-dash.txt 1 hw-id
expect email.txt 1 email
expect noreply.txt 0
expect date.txt 1 date
expect crates-crates.inc 0
expect png-comment.png 1 png-text
expect png-plain.png 0

[ $fail = 0 ] && echo "all passed"
exit $fail
