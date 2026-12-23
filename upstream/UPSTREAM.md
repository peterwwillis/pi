# Upstream-tracking patch set

This fork keeps Pi close to upstream while carrying the configurable-timeouts change.

## Layout

| Branch | Purpose |
|---|---|
| `main` | The fork's integration branch. Until the fork PR merges it mirrors `upstream/main`; after merge it holds the fork's changes. |
| `upstream/main` | Pristine upstream tracking branch. Never commit locally. |
| `feat/configurable-timeouts` | Topic branch for the PR inside this fork: <https://github.com/peterwwillis/pi/pull/1> |
| `timeouts/v1.11.0` | The same change adapted to tag `v1.11.0`, for applying to a release checkout. |
| `maintain/upstream-patches` | This document, the helper scripts, and the exported patch sets. |

PRs stay in this fork. Do not open a PR, issue, or comment in `earendil-works/pi` unless the user directly asks for it.

Exported patch sets live under `upstream/patches/`:

- `upstream/patches/main/` applies to the `main` base recorded in `base.txt` (currently `upstream/main` `2792f47500`).
- `upstream/patches/v1.11.0/` applies to tag `v1.11.0`.

Each directory has `base.txt` recording the target ref, base commit, branch, and head commit, plus numbered `*.patch` files produced with `git format-patch`.

## Remotes

```sh
git remote add upstream https://github.com/earendil-works/pi.git
git fetch upstream --tags --prune
```

## PR inside the fork

Make a topic branch, push it to the fork, and open the PR against the fork's `main`:

```sh
git push -u origin feat/<topic>
gh pr create --repo peterwwillis/pi --base main --head feat/<topic>
```

The URL must be under `peterwwillis/pi`; `--repo earendil-works/pi` is never used here without direct user approval.

## After the PR merges: patch-set maintenance

The fork's `main` now has the merged change. Keep it reproducible as a patch series relative to upstream:

```sh
git fetch upstream --tags --prune
git checkout main
git pull --ff-only origin main
upstream/scripts/export-patchset.sh upstream/main main main
```

Commit the updated `upstream/patches/` on `maintain/upstream-patches`.

When upstream publishes a new release or commits:

```sh
upstream/scripts/apply-patchset.sh upstream/main upstream/patches/main main-update
# Resolve any conflicts, then run build/check/tests.
upstream/scripts/verify-patchset.sh upstream/main upstream/patches/main --check
git push --force-with-lease origin main-update:main
git checkout main && git pull --ff-only origin main
upstream/scripts/export-patchset.sh upstream/main main main
```

The same applies to a release tag after creating/updating a tag-specific branch:

```sh
git checkout -b timeouts/v1.11.1 v1.11.1
git cherry-pick <base>..feat/configurable-timeouts
upstream/scripts/export-patchset.sh v1.11.1 timeouts/v1.11.1 v1.11.1
upstream/scripts/verify-patchset.sh v1.11.1 upstream/patches/v1.11.1
```

## Helper scripts

The scripts and exported patches live on `maintain/upstream-patches`. Keep that branch checked out in a second worktree so its scripts and output directory stay available while you work on another branch:

```sh
git worktree add ../pi-maintain maintain/upstream-patches
```

- `../pi-maintain/upstream/scripts/sync-branch.sh [target-ref] [label]` — fetch upstream, rebase the current topic branch onto `target-ref`, and export patches into `../pi-maintain/upstream/patches/<label>/`.
- `../pi-maintain/upstream/scripts/export-patchset.sh <base-ref> [branch] [label]` — export an already-committed branch (for example merged `main`) relative to a base.
- `../pi-maintain/upstream/scripts/apply-patchset.sh <upstream-ref> <patch-dir> [new-branch]` — create/reset a branch at the upstream ref and apply the patch series with `git am --3way`.
- `../pi-maintain/upstream/scripts/verify-patchset.sh <upstream-ref> <patch-dir> [--quick|--check]` — fresh clone of upstream at the ref, apply patches, install/build/test. `--check` also runs `npm run check` (may fail on old release tags because of generated model data or older lint baselines).

## Conflict handling

When `sync-branch.sh` or `apply-patchset.sh` stops:

1. `git status` lists the conflicted files.
2. Keep upstream's surrounding code and reapply our timeout lines on top. Typical conflicts are changelog headings, nearby imports, or a moved/changed timeout constant.
3. `git add <file>` and `git rebase --continue` (or `git am --continue`) until complete.
4. Re-export the patch set for the new base and run `verify-patchset.sh` before pushing.

## Proof runs

- `upstream/patches/v1.11.0/0001-feat-timeouts.patch` applied to a fresh `v1.11.0` clone, built, and passed the timeout tests. (`npm run check` on that tag is noisy today because of generated model data and lint baseline warnings; see the misc-tasks log.)
- `upstream/patches/main/0001-feat-timeouts.patch` applied to a fresh `main` clone, built, passed `npm run check`, and passed the timeout tests.
- Generic skill scripts exported the Pi fork patch series and applied the `v1.11.0` patch series onto a fresh `v1.11.0` branch with `git am --3way`.
- Full Pi suite on PR `peterwwillis/pi#1`: 26800 passed; 7 failures reproduce on clean `main` with the same in-home temp dir because the tests walk ancestors and see `~/.agents/skills`; 1 OAuth socket test was flaky in the full run and passed alone.

Commands and results are recorded in the misc-tasks repo at
`2026-12-23-pi-timeouts-fork/pi-timeouts-fork-log.md`.
