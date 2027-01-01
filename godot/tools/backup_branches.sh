#!/usr/bin/env bash
# Keeps the commits of several local work branches safe on GitHub without creating branches there: one merge-style commit (the tree of main, every branch head as a parent)
# is pushed to the backup branch. Nothing local is touched. Only COMMITTED work is kept.
#   godot/tools/backup_branches.sh w150-hero w150-city ...
# To get a branch back: git fetch origin <backup branch>; git log --format='%h %P' -1 FETCH_HEAD; git branch w150-hero <parent sha> (the commit message names each one).
set -euo pipefail
BR="${WIP_BRANCH:-claude/determined-bardeen-mvwr5u}"
exec 9>/tmp/backup_branches.lock
flock 9
git fetch -q origin "$BR"
tip="$(git rev-parse FETCH_HEAD)"
args=(-p "$tip"); msg="Backup of work in progress (not for main)"$'\n'
new=0
for b in "$@"; do
	h="$(git rev-parse --verify -q "refs/heads/$b")" || continue
	msg+=$'\n'"$b $h"
	if ! git merge-base --is-ancestor "$h" "$tip"; then args+=(-p "$h"); new=1; fi
done
[ "$new" = 1 ] || { echo "backup: nothing new"; exit 0; }
c="$(git commit-tree "$(git rev-parse 'refs/heads/main^{tree}')" "${args[@]}" -m "$msg")"
git push -q origin "$c:refs/heads/$BR"
echo "backup ${c:0:8} pushed to $BR"
