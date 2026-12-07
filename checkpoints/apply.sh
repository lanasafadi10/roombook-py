#!/usr/bin/env bash
# Opens a new branch from your main, in the exact state of one checkpoint. Use it when you fell behind.
#
#   bash checkpoints/apply.sh s3-hooks        (or s4-w1, or s5-issue-a in Python)
#
# On that branch, src/, tests/ and every file of the checkpoint become the course version.
# Everything else (notes/, docs/arena/, your skills) stays yours. Your main does not change.
# Uncommitted work is put aside with git stash, never deleted.
set -eu
die() { echo "error: $1" >&2; exit 1; }

cd "$(git rev-parse --show-toplevel)"
name=${1:-}
[ -n "$name" ] || die "which checkpoint? For example: bash checkpoints/apply.sh s3-hooks"
name=${name##*/}
name=${name%.patch}
git rev-parse -q --verify course/main >/dev/null || die "there is no course/main. Do part 5 of the guide, then: git fetch course"
git cat-file -e "course/main:checkpoints/$name.patch" 2>/dev/null || die "no checkpoint $name in course/main. Try: git fetch course"
[ ! -e "$(git rev-parse --git-path MERGE_HEAD)" ] || die "you are in the middle of a merge. Finish it, or: git merge --abort"
git rev-parse -q --verify refs/heads/main >/dev/null || die "there is no branch main"

branch="catchup-$name"
n=2
while git rev-parse -q --verify "refs/heads/$branch" >/dev/null; do branch="catchup-$name-$n"; n=$((n + 1)); done

patch=$(mktemp)
trap 'rm -f "$patch"' EXIT
git show "course/main:checkpoints/$name.patch" > "$patch"

from=$(git branch --show-current)
from=${from:-main}
if [ -n "$(git status --porcelain)" ]; then
  git stash push -q --include-untracked -m "before $branch"
  echo "Your uncommitted work is in the stash: $(git stash list -1 --format='%gd %gs')"
  echo "To get it back later: git switch $from    and then: git stash pop"
fi
git switch -q -c "$branch" main

# src, tests and the checkpoint's own files: exactly as in the course, so that the patch always fits.
{ printf 'src\ntests\n'; git apply --numstat "$patch" | cut -f3; } | while IFS= read -r p; do
  git rm -r -q -f --ignore-unmatch -- "$p"
  # ls-tree, not "cat-file course/main:$p": Git Bash rewrites an argument like a:.b as a Windows path.
  if [ -n "$(git ls-tree course/main -- "$p")" ]; then git checkout -q course/main -- "$p"; fi
done
git apply --index "$patch" || die "the checkpoint did not apply. Your main is unchanged. Go back with: git switch -f main"

echo "You are on the new branch $branch, in the state of $name. Nothing is committed yet:"
git status --short
