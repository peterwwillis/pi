# Upstream-tracking patch set

This fork keeps Pi close to upstream while carrying the configurable-timeouts change.

## Layout

| Branch | Purpose |
|---|---|
| `main` | Pristine mirror of `upstream/main`. Never commit directly. |
| `feat/configurable-timeouts` | Topic branch for the upstream PR, rebased onto `upstream/main`. |
| `timeouts/v1.11.0` | The same change adapted to tag `v1.11.0`, for applying to a release checkout. |
| `maintain/upstream-patches` | This document, the helper scripts, and the exported patch sets. |

Exported patch sets live under `upstream/patches/`:

- `upstream/patches/main/` applies to `upstream/main` (the next release).
- `upstream/patches/v1.11.0/` applies to tag `v1.11.0`.

Each directory has `base.txt` recording the target ref, base commit, branch, and head commit, plus numbered `*.patch` files produced with `git format-patch`.

## Remotes

A fresh clone needs the upstream remote:

```sh
git remote add upstream https://github.com/earendil-works/pi.git
git fetch upstream --tags --prune
```

Keep the fork's `main` equal to `upstream/main`:

```sh
git checkout main
git fetch upstream --tags
git merge --ff-only upstream/main
git push origin main
```

## Updating for a new upstream release or main

The scripts and exported patches live on `maintain/upstream-patches`. Keep that branch checked out in a second worktree and invoke its scripts from the topic branch worktree:

```sh
git worktree add ../pi-maintain maintain/upstream-patches
```

1. Check out the branch you maintain (for example `feat/configurable-timeouts`).
2. Run the sync script from that worktree with the target ref and the patch label:

   ```sh
   ../pi-maintain/upstream/scripts/sync-branch.sh upstream/main main
   ```

   The script rebases the current worktree's branch and writes the exported patches into the maintenance worktree.

   For a release tag:

   ```sh
   git checkout -b timeouts/v1.11.1 v1.11.1
   # Bring the topic commits over; see "Release branch" below.
   ../pi-maintain/upstream/scripts/sync-branch.sh v1.11.1 v1.11.1
   ```

   The script fetches `upstream`, rebases the current branch onto the target, and regenerates the patch series.

3. Push the updated topic branch to the fork with lease protection:

   ```sh
   git push --force-with-lease origin feat/configurable-timeouts
   ```

   If the upstream PR is open, GitHub updates the PR automatically. Do not force-push `main`.

4. Verify the exported patch set on a fresh upstream checkout:

   ```sh
   ../pi-maintain/upstream/scripts/verify-patchset.sh v1.11.0 upstream/patches/v1.11.0
   ../pi-maintain/upstream/scripts/verify-patchset.sh main upstream/patches/main --check
   ```

   The verifier clones upstream at the ref, applies every patch with `git apply`, then runs `npm ci --ignore-scripts`, `npm run hydrate:model-data`, `npm run build`, and the timeout tests. Add `--check` to also run `npm run check` (on old release tags that check can fail on the tag's own generated data or older lint baseline, unrelated to the patch). Use `--quick` to check only that the patches apply.

5. Commit the changed `upstream/patches/` directory on `maintain/upstream-patches` and push that branch. Never merge the maintenance branch into `main` or into the PR branch.

## Release branch

A release tag can have different context around changed files (for example changelog headings or nearby imports). When a patch does not apply to a tag, create or rebase the release branch manually:

```sh
git fetch upstream --tags
git checkout -b timeouts/v1.11.0 v1.11.0
git cherry-pick <base>..feat/configurable-timeouts
```

Resolve the small context conflicts, keeping the release's surrounding code and adding the timeout changes. Then export and verify it:

```sh
../pi-maintain/upstream/scripts/sync-branch.sh v1.11.0 v1.11.0
../pi-maintain/upstream/scripts/verify-patchset.sh v1.11.0 upstream/patches/v1.11.0
```

For the next release, replace `v1.11.0` with the new tag and repeat. Keep the PR branch based on `upstream/main`; keep release branches based on their tags.

## Conflict handling

When `sync-branch.sh` stops in a rebase:

1. `git status` lists the conflicted files.
2. Keep upstream's surrounding changes and reapply our timeout lines on top. Conflicts here are normally one of:
   - changelog headings (`## [Unreleased]` versus a release heading),
   - an import line near the timeout import,
   - a nearby timeout constant that upstream moved or changed.
3. `git add <file>` and `git rebase --continue` until the rebase completes.
4. Re-run the sync script with the same arguments to regenerate the patches.
5. Run the verify script on `<target>` and `upstream/patches/<label>` before pushing.

If a conflict is large or a timeout was added upstream, adapt the change rather than dropping it, and note the decision in the PR or the misc-tasks write-up.

## Proof runs

The workflow was exercised on both targets in this fork:

- `upstream/patches/v1.11.0/0001-feat-timeouts.patch` applied to a fresh `v1.11.0` clone, built, and passed the timeout tests. (`npm run check` on that tag is noisy today because of generated model data and lint baseline warnings; see the misc-tasks log.)
- `upstream/patches/main/0001-feat-timeouts.patch` applied to a fresh `main` clone, built, passed `npm run check`, and passed the timeout tests.

Commands and results are recorded in the misc-tasks repo at
`2026-12-23-pi-timeouts-fork/pi-timeouts-fork-log.md`.
