#!/bin/sh
# Export a branch as a patch series relative to an upstream base ref.
#
# Usage: export-patchset.sh <base-ref> [branch] [label]
#   base-ref  Upstream ref the branch is based on (for example upstream/main or v1.2.3).
#   branch    Branch to export (default: current branch).
#   label     Output directory under upstream/patches (default derived from base-ref).
# Env:
#   PATCH_ROOT  Output root; default "$(git rev-parse --show-toplevel)/upstream/patches"
set -eu

if [ $# -lt 1 ]; then
	echo "Usage: $0 <base-ref> [branch] [label]" >&2
	exit 2
fi

root=$(git rev-parse --show-toplevel)
base=$1
branch=${2:-$(git symbolic-ref --short HEAD)}
label=${3:-}
if [ -z "$label" ]; then
	case "$base" in
		upstream/main|main|*/main) label=main ;;
		*) label=$(printf '%s' "$base" | sed 's#[^A-Za-z0-9._-]#-#g') ;;
	esac
fi

git rev-parse --verify "${base}^{commit}" >/dev/null
git rev-parse --verify "${branch}^{commit}" >/dev/null

count=$(git rev-list --count "${base}..${branch}")
if [ "$count" -eq 0 ]; then
	echo "No commits between $base and $branch; nothing to export." >&2
	exit 1
fi

patch_root=${PATCH_ROOT:-$root/upstream/patches}
outdir="$patch_root/$label"
mkdir -p "$outdir"
rm -f "$outdir"/*.patch "$outdir"/base.txt

git format-patch --no-signature --output-directory "$outdir" "${base}..${branch}" >/dev/null
{
	echo "target=$base"
	echo "base=$(git rev-parse "${base}^{commit}")"
	echo "branch=$branch"
	echo "head=$(git rev-parse "${branch}^{commit}")"
} > "$outdir/base.txt"

echo "Exported $count patch(es) from $branch to $outdir"
