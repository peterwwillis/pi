#!/bin/sh
# Rebase the current topic branch onto an upstream ref and export its patch series.
#
# Usage: upstream/scripts/sync-branch.sh [target-ref] [patch-label]
#   target-ref   Default: upstream/main.
#   patch-label  Default derived from target-ref ("main" for upstream/main).
#
# The working tree must be clean. Run this on the branch you are maintaining
# (for example feat/configurable-timeouts or timeouts/v1.11.0).
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
maint_root=$(CDPATH= cd -- "$script_dir/../.." && pwd)
target=${1:-upstream/main}
label=${2:-}

if [ -z "$label" ]; then
	case "$target" in
		upstream/main|main) label=main ;;
		*) label=$(printf '%s' "$target" | sed 's#[^A-Za-z0-9._-]#-#g') ;;
	esac
fi

if ! git remote get-url upstream >/dev/null 2>&1; then
	git remote add upstream "${UPSTREAM_URL:-https://github.com/earendil-works/pi.git}"
fi

git fetch upstream --tags --prune

if ! git diff --quiet || ! git diff --cached --quiet; then
	echo "Working tree is not clean. Commit or stash changes first." >&2
	exit 1
fi

branch=$(git symbolic-ref --short HEAD 2>/dev/null || true)
if [ -z "$branch" ] || [ "$branch" = "main" ] || [ "$branch" = "upstream-main" ]; then
	echo "Check out a topic branch (not main/detached HEAD) before running this script." >&2
	exit 1
fi

git rev-parse --verify "${target}^{commit}" >/dev/null

echo "Rebasing $branch onto $target..."
if ! git rebase "$target"; then
	cat >&2 <<EOF
Rebase stopped with conflicts.

1. Resolve conflicts in $(pwd) (keep upstream changes around our additions).
2. git add <resolved files> && git rebase --continue
3. Re-run this script with the same arguments to export the patch set.
EOF
	exit 1
fi

outdir="$maint_root/upstream/patches/$label"
mkdir -p "$outdir"
find "$outdir" -maxdepth 1 -type f \( -name '*.patch' -o -name 'base.txt' \) -delete

count=$(git rev-list --count "${target}..HEAD")
if [ "$count" -eq 0 ]; then
	echo "No commits between $target and $branch; nothing to export." >&2
	exit 1
fi

git format-patch --no-signature --output-directory "$outdir" "${target}..HEAD" >/dev/null
{
	echo "target=$target"
	echo "base=$(git rev-parse "${target}^{commit}")"
	echo "branch=$branch"
	echo "head=$(git rev-parse HEAD)"
} > "$outdir/base.txt"

echo "Exported $count patch(es) to $outdir"
