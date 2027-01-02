#!/bin/bash
# Ends well only when "iOS compile" has compiled this commit of a work branch and all its tests without a screen are green.
# A complete recording takes every Mac for an hour, so it does not begin before that, and it never takes an older commit
# instead. A commit that changes no code has the answer of the newest one before it.
set -euo pipefail
runs() {
  gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ios-compile.yml/runs?branch=$GITHUB_REF_NAME&event=push&per_page=50" \
    --jq '.workflow_runs[]|[.head_sha,.status,(.conclusion//"-")]|@tsv'
}
newest() {
  while read -r commit status conclusion; do
    git merge-base --is-ancestor "$commit" HEAD 2>/dev/null && echo "$commit $status $conclusion" && return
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
  echo "${commit:0:8} compiles and its tests are green"
  exit
fi
echo "::error::Nothing is recorded: iOS compile says ${status:-nothing} ${conclusion:-} for ${commit:-this commit}. Repair that, or run it again, and then run this again."
exit 1
