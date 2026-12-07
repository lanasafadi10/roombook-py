# Checkpoints

Ready states for the main exercises, for anyone who fell behind (or wants the fast track).
Session 2, in a clean working folder:

```bash
git apply checkpoints/s2-fix.patch
```

Session 3 and later. Your `main` already holds your own work, so a script builds the branch:

```bash
bash checkpoints/apply.sh s3-hooks
git commit -m "Catch up: s3-hooks"
```

It opens a new branch `catchup-s3-hooks` from your `main`. On that branch `src/`, `tests/` and every file of the
checkpoint become the course version; everything else stays yours. `main` does not change. Uncommitted work is put in
`git stash`, not deleted. Merge the branch into `main` (with a PR) only if you want to continue from the checkpoint.
In session 5, this replaces your session 4 waitlist code on `main` too; it stays in the history.

| Patch | What you get | Session |
|---|---|---|
| `s2-fast-track.patch` | Seeds the fast track: a test that pins the Friday-hours bug (issue 002). | S2 |
| `s2-fix.patch` | Issue 001 done: the back-to-back regression test plus the `<` fix. | S2 |
| `s3-hooks.patch` | Everything in `s2-fix`, plus a working `CLAUDE.md`, `.claude/settings.json` (allow/ask/deny, both hooks with `onFailure: block`) and `docs/arena/core-rules.md` protected. The state right before the S3 attack block. | S3 |
| `s4-w1.patch` | Everything in `s3-hooks`, plus the approved spec 0003, the task plan, the W1 failing tests (red because the feature is missing) and `Edit(tests/**)` in `deny`. The state right before W2. | S4 |
| `s5-issue-a.patch` | **Python only.** Everything in `s3-hooks`, plus the S5 git rules and git guard, the spec-check Action, the PR template, spec 0004 and issue A (series preview) merged. The state right after issue A. | S5 |
