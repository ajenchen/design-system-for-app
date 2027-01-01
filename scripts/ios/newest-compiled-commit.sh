#!/bin/bash
# Prints the newest commit of a work branch that the workflow "iOS compile" found free of errors. Several people push to one
# branch, and a mistake of one of them should not leave the others without pictures. Without an answer it prints HEAD.
set -euo pipefail
runs() {
  gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ios-compile.yml/runs?branch=$GITHUB_REF_NAME&per_page=50" \
    --jq '.workflow_runs[]|select(.status=="in_progress" or .conclusion=="success" or .conclusion=="failure")|[.head_sha,.status,(.conclusion//"-")]|@tsv'
}
# A check that is running answers in about three minutes, and its workflow stops it after 15. Nobody goes on without it: that
# recorded an older commit. One that waits for a Mac, was cancelled or was skipped says nothing about its commit, and the
# build of the recording finds out as soon.
for _ in $(seq 1 60); do
  answers=$(runs)
  grep -q in_progress <<< "$answers" || break
  sleep 15
done
read -r _ _ conclusion <<< "$answers"
# No answer after it speaks against a later commit.
if [ "${conclusion:--}" = success ]; then
  git rev-parse HEAD
  exit
fi
while read -r commit _ conclusion; do
  if [ "$conclusion" = success ] && git merge-base --is-ancestor "$commit" HEAD 2>/dev/null; then
    echo "$commit"
    exit
  fi
done <<< "$answers"
git rev-parse HEAD
