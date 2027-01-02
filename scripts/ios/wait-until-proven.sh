#!/bin/bash
# Ends well only when "iOS compile" has compiled this commit of a work branch. A complete recording takes every Mac for an
# hour, so it does not begin before that, and it never takes an older commit instead. A commit that changes no code has the
# answer of the newest one before it. The tests without a screen run beside it, on the Macs that they got first: what one of
# them finds makes only the screens of that code old, and nothing is merged before all of them are green.
set -euo pipefail
R=repos/$GITHUB_REPOSITORY/actions
runs() {
  gh api "$R/workflows/ios-compile.yml/runs?branch=$GITHUB_REF_NAME&event=push&per_page=50" --jq '.workflow_runs[]|[.head_sha,.id]|@tsv'
}
newest() {
  while read -r commit run; do
    git merge-base --is-ancestor "$commit" HEAD 2>/dev/null || continue
    echo "$commit $(gh api "$R/runs/$run/jobs" --jq '.jobs[]|select(.name=="Everything compiles")|[.status,(.conclusion//"-")]|@tsv')" && return
  done <<< "$(runs)"
}
# It may not have been registered yet when this begins.
sleep "${FIRST_WAIT:-20}"
for _ in $(seq 1 "${TRIES:-120}"); do
  read -r commit status conclusion <<< "$(newest)" || true
  [ "${status:-}" = completed ] && break
  sleep 15
done
if [ "${status:-}" = completed ] && [ "$conclusion" = success ]; then
  echo "${commit:0:8} compiles"
  exit
fi
echo "::error::Nothing is recorded: iOS compile says ${status:-nothing} ${conclusion:-} for ${commit:-this commit}. Repair that, or run it again, and then run this again."
exit 1
