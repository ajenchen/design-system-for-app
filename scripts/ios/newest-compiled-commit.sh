#!/bin/bash
# Prints the newest commit of a work branch that the workflow "iOS compile" found free of errors. Several people push to one
# branch, and a mistake of one of them should not leave the others without pictures. Without an answer it prints HEAD.
set -euo pipefail
runs() {
  gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ios-compile.yml/runs?branch=$GITHUB_REF_NAME&per_page=50" \
    --jq '.workflow_runs[]|select(.conclusion!="cancelled")|[.head_sha,.status,(.conclusion//"-")]|@tsv'
}
# A check that is running answers within one or two minutes. One that still waits for a Mac is not worth waiting for: its
# commit has its own run of this workflow.
for _ in $(seq 1 8); do
  runs | grep -q in_progress || break
  sleep 15
done
read -r _ _ conclusion < <(runs) || true
# No compile run after it means that later commits did not change the app.
if [ "${conclusion:--}" = success ]; then
  git rev-parse HEAD
  exit
fi
while read -r commit _ conclusion; do
  if [ "$conclusion" = success ] && git merge-base --is-ancestor "$commit" HEAD 2>/dev/null; then
    echo "$commit"
    exit
  fi
done < <(runs)
git rev-parse HEAD
