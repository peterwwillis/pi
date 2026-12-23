#!/bin/sh
# Create or reset a branch at an upstream ref, then apply a patch series on top.
#
# Usage: apply-patchset.sh <upstream-ref> <patch-dir> [new-branch]
#   upstream-ref  Ref to base the new branch on (for example upstream/main or v1.2.3).
#   patch-dir     Directory containing 000*.patch files.
#   new-branch    Branch to create/reset (default: patch-update).
# Env:
#   UPSTREAM_REMOTE  Default: upstream
#   UPSTREAM_URL     Used to add the upstream remote when missing
set -eu

if [ $# -lt 2 ]; then
	echo "Usage: $0 <upstream-ref> <patch-dir> [new-branch]" >&2
	exit 2
fi

root=$(git rev-parse --show-toplevel)
target=$1
patch_dir=$2
branch=${3:-patch-update}
remote=${UPSTREAM_REMOTE:-upstream}
url=${UPSTREAM_URL:-}

case "$patch_dir" in
	/*) ;;
	*) patch_dir="$root/$patch_dir" ;;
esac
if [ ! -d "$patch_dir" ]; then
	echo "Patch directory not found: $patch_dir" >&2
	exit 1
fi

if ! git remote get-url "$remote" >/dev/null 2>&1; then
	if [ -z "$url" ]; then
		echo "Remote '$remote' is missing and UPSTREAM_URL is not set." >&2
		exit 1
	fi
	git remote add "$remote" "$url"
fi
git fetch "$remote" --tags --prune
git rev-parse --verify "${target}^{commit}" >/dev/null

if ! git diff --quiet || ! git diff --cached --quiet; then
	echo "Working tree is not clean. Commit or stash changes first." >&2
	exit 1
fi

git checkout -B "$branch" "$target"

applied=0
for patch in "$patch_dir"/*.patch; do
	[ -e "$patch" ] || continue
	if ! git am --3way "$patch"; then
		cat >&2 <<EOF
Applying $(basename "$patch") stopped on a conflict.

Resolve the conflicts in $(pwd), then:
  git add <resolved files>
  git am --continue
Re-run the project's tests and export the updated patch set for the new base.
EOF
		exit 1
	fi
	applied=$((applied + 1))
done

if [ "$applied" -eq 0 ]; then
	echo "No .patch files in $patch_dir" >&2
	exit 1
fi

echo "Applied $applied patch(es) onto $target as branch $branch."
echo "Next: run build/check/tests, then update main (or push $branch and merge inside the fork)."
