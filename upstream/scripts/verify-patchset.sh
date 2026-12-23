#!/bin/sh
# Apply an exported patch set to a fresh clone of upstream and build/check/test it.
#
# Usage: upstream/scripts/verify-patchset.sh <upstream-ref> <patch-dir> [--quick|--check]
#   upstream-ref  Tag or branch in the upstream repository (for example v1.11.0 or main).
#   patch-dir     Directory containing 000*.patch files (relative to repo root or absolute).
#   --quick       Only verify that the patches apply; skip install, build, and tests.
#   --check       Also run npm run check (may fail on old release tags because of
#                 generated model data or older lint baselines).
set -eu

if [ $# -lt 2 ]; then
	echo "Usage: $0 <upstream-ref> <patch-dir> [--quick|--check]" >&2
	exit 2
fi

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
maint_root=$(CDPATH= cd -- "$script_dir/../.." && pwd)
target=$1
patch_dir=$2
mode=${3:-}

case "$patch_dir" in
	/*) ;;
	*) patch_dir="$maint_root/$patch_dir" ;;
esac

if [ ! -d "$patch_dir" ]; then
	echo "Patch directory not found: $patch_dir" >&2
	exit 1
fi

url=${UPSTREAM_URL:-https://github.com/earendil-works/pi.git}
work_root=${UPSTREAM_VERIFY_DIR:-$HOME/.cache/pi-upstream-verify}
mkdir -p "$work_root"
safe=$(printf '%s' "$target" | sed 's#[^A-Za-z0-9._-]#-#g')
clone="$work_root/$safe"

rm -rf "$clone"
echo "Cloning $url at $target into $clone..."
git clone --depth 1 --branch "$target" "$url" "$clone" >/dev/null 2>&1
cd "$clone"

applied=0
for patch in "$patch_dir"/*.patch; do
	[ -e "$patch" ] || continue
	git apply --check "$patch"
	git apply "$patch"
	applied=$((applied + 1))
	echo "Applied $(basename "$patch")"
done
if [ "$applied" -eq 0 ]; then
	echo "No .patch files in $patch_dir" >&2
	exit 1
fi
git diff --check
echo "Patch set applies cleanly to $target."

if [ "$mode" = "--quick" ]; then
	exit 0
fi

npm ci --ignore-scripts
npm run hydrate:model-data
npm run build
if [ "$mode" = "--check" ]; then
	npm run check
fi

(cd packages/ai && node ../../node_modules/vitest/dist/cli.js --run test/timeouts.test.ts)
(cd packages/coding-agent && node ../../node_modules/vitest/dist/cli.js --run \
	test/timeouts.test.ts test/config-schemas.test.ts test/resolve-config-value.test.ts \
	test/settings-manager.test.ts test/http-dispatcher.test.ts)

echo "Verified $target: patch set applies, builds, and passes timeout tests."
