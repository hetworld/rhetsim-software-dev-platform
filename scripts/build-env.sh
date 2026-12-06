#!/usr/bin/env bash
# Build the SDK development environment from the fetched env asset.
#
# The env recipes run with RHETSIM_CLI pointing at the downloaded simulator;
# component sources and build caches can be reused from a local checkout
# (--source-cache/--shared-cache) for offline acceptance.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$ROOT/scripts/lib/common.sh"

INSTANCE="riscv-virt"
FORCE=0
SOURCE_CACHE="${RHETSIM_SOURCE_CACHE:-/home/leo/leo/workspace/rhetsim-dev-platform/repos}"
SHARED_CACHE="${RHETSIM_SHARED_CACHE:-/home/leo/leo/workspace/rhetsim-dev-platform/workspace/shared}"
FRESH=0
while [ $# -gt 0 ]; do
    case "$1" in
        --instance) INSTANCE="$2"; shift 2 ;;
        --instance=*) INSTANCE="${1#*=}"; shift ;;
        --force) FORCE=1; shift ;;
        --source-cache) SOURCE_CACHE="$2"; shift 2 ;;
        --source-cache=*) SOURCE_CACHE="${1#*=}"; shift ;;
        --shared-cache) SHARED_CACHE="$2"; shift 2 ;;
        --shared-cache=*) SHARED_CACHE="${1#*=}"; shift ;;
        --fresh) FRESH=1; shift ;;
        --help|-h)
            echo "usage: $0 [--instance NAME] [--force] [--fresh]"
            echo "          [--source-cache DIR] [--shared-cache DIR]"
            exit 0
            ;;
        *) die "unknown argument: $1" ;;
    esac
done

require_file "$INPUTS_DIR/release.json"
require_cmd python3 tar

version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$INPUTS_DIR/release.json")"
cli_root="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli"]["root"])' "$INPUTS_DIR/release.json")"
cli_build_id="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli"]["build_id"])' "$INPUTS_DIR/release.json")"
env_root="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["env"]["root"])' "$INPUTS_DIR/release.json")"
cli="$cli_root/rhetsim-cli"
require_file "$cli"

work="$WORK_DIR/env-$version"
if [ -d "$work" ] && [ "$FORCE" -eq 0 ]; then
    log "reusing $work (use --force to rebuild)"
else
    rm -rf "$work"
    mkdir -p "$work"
    cp -a "$env_root"/. "$work"/
    log "extracted env to $work"
fi

if [ "$FRESH" -eq 0 ]; then
    if [ -d "$SOURCE_CACHE" ] && [ ! -e "$work/repos" ]; then
        ln -s "$SOURCE_CACHE" "$work/repos"
        log "component source cache: $SOURCE_CACHE"
    fi
    if [ -d "$SHARED_CACHE" ]; then
        mkdir -p "$work/workspace"
        if [ ! -e "$work/workspace/shared" ]; then
            ln -s "$SHARED_CACHE" "$work/workspace/shared"
        fi
        log "shared build cache: $SHARED_CACHE"
    fi
fi

cd "$work"
./run.sh create "$INSTANCE" --no-worktrees --force >/dev/null
RHETSIM_SRC="$work" RHETSIM_CLI="$cli" RHETSIM_CLI_BUILD_ID="$cli_build_id" \
    ./run.sh build "$INSTANCE"

sysroot=""
for candidate in "$work"/workspace/shared/toolchain/rv64ima-*; do
    if [ -x "$candidate/sysroot/bin/musl-gcc" ]; then
        sysroot="$candidate/sysroot"
    fi
done
[ -n "$sysroot" ] ||
    die "no toolchain sysroot found; build one with tools/toolchain/build-toolchain.sh"

ws="$work/workspace/instances/$INSTANCE"
require_file "$ws/bin/rhetsim-cli"
require_file "$ws/bin/Image"
require_file "$ws/bin/initramfs.cpio"

python3 - "$work" "$version" "$INSTANCE" "$ws" "$cli" "$cli_build_id" "$sysroot" <<'PY'
import json
import sys
from pathlib import Path

work, version, instance, ws, cli, build_id, sysroot = sys.argv[1:]
payload = {
    "env_version": version,
    "instance": instance,
    "env_root": str(Path(work).resolve()),
    "instance_workspace": str(Path(ws).resolve()),
    "rhetsim_cli": str(Path(cli).resolve()),
    "rhetsim_cli_build_id": build_id,
    "sysroot": str(Path(sysroot).resolve()),
}
Path(work, "state.json").write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n")
print(json.dumps(payload, indent=2, sort_keys=True))
PY
log "SDK development environment ready: $work"
