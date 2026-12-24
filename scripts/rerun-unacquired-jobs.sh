#!/usr/bin/env bash
# Reruns a CI run whose jobs were cancelled because GitHub had no free machine
# for them. A run with a real failure, or one that somebody cancelled, is left
# alone. Used by .github/workflows/rerun.yml; needs gh and jq.
#
#   scripts/rerun-unacquired-jobs.sh <run id> <attempt> [--dry-run]
set -euo pipefail

max_reruns=3
run=${1:?run id missing}
attempt=${2:?attempt missing}
dry_run=${3:-}
repo=${GITHUB_REPOSITORY:-artembru/brud-text}

if ((attempt > max_reruns)); then
    echo "Not rerun: already rerun $max_reruns times."
    exit 0
fi

unsuccessful=$(gh api "repos/$repo/actions/runs/$run/attempts/$attempt/jobs?per_page=100" |
    jq -c '[.jobs[] | select(.conclusion != "success" and .conclusion != "skipped")]')

if jq -e 'any(.[]; .conclusion != "cancelled" or (.steps | length) > 0)' <<<"$unsuccessful" >/dev/null; then
    echo "Not rerun: a job started and did not pass."
    exit 0
fi

messages=""
for job in $(jq -r '.[].id' <<<"$unsuccessful"); do
    messages+=$(gh api "repos/$repo/check-runs/$job/annotations" --jq '.[].message')$'\n'
done

# GitHub reports the shortage only in this note; the job itself just says
# "cancelled", as it does when a person cancels it.
if [[ $messages == *"The run was canceled by"* || $messages != *"was not acquired by Runner"* ]]; then
    echo "Not rerun: no job was cancelled for want of a machine."
    exit 0
fi

echo "Rerunning: no free machine on attempt $attempt."
[[ $dry_run == --dry-run ]] || gh api --method POST "repos/$repo/actions/runs/$run/rerun-failed-jobs" --silent
