#!/usr/bin/env bash
# Fetch, verify and extract the rhetsim-cli and SDK env release assets.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$ROOT/scripts/lib/common.sh"

VERSION="${RHETSIM_SDK_VERSION:-0.3.0}"
DEV_RELEASES="${RHETSIM_DEV_PLATFORM_RELEASES:-/home/leo/leo/workspace/rhetsim-dev-platform/workspace/dist/releases}"
CLI_TARBALL=""
ENV_TARBALL=""
DEST="$INPUTS_DIR"
FORCE=0
while [ $# -gt 0 ]; do
    case "$1" in
        --version) VERSION="$2"; shift 2 ;;
        --version=*) VERSION="${1#*=}"; shift ;;
        --rhetsim-tarball) CLI_TARBALL="$2"; shift 2 ;;
        --rhetsim-tarball=*) CLI_TARBALL="${1#*=}"; shift ;;
        --env-tarball) ENV_TARBALL="$2"; shift 2 ;;
        --env-tarball=*) ENV_TARBALL="${1#*=}"; shift ;;
        --dest) DEST="$2"; shift 2 ;;
        --dest=*) DEST="${1#*=}"; shift ;;
        --force) FORCE=1; shift ;;
        --help|-h)
            echo "usage: $0 [--version VER] [--rhetsim-tarball PATH]"
            echo "          [--env-tarball PATH] [--dest DIR] [--force]"
            exit 0
            ;;
        *) die "unknown argument: $1" ;;
    esac
done

require_cmd python3 tar sha256sum
arch="$(uname -m)"
CLI_TARBALL="${CLI_TARBALL:-$DEV_RELEASES/rhetsim-cli-$VERSION-$arch.tar.gz}"
ENV_TARBALL="${ENV_TARBALL:-$DEV_RELEASES/rhetsim-sdk-env-$VERSION.tar.gz}"
require_file "$CLI_TARBALL"
require_file "$ENV_TARBALL"

mkdir -p "$DEST"
if [ "$FORCE" -eq 1 ]; then
    rm -rf "$DEST"/rhetsim-cli-* "$DEST"/rhetsim-sdk-env-* "$DEST/release.json"
fi

fetch_one() {
    local archive="$1"
    local checksum="$archive.sha256"
    local dir base expected actual
    require_file "$checksum"
    base="$(basename "$archive")"
    expected="$(awk '{print $1}' "$checksum")"
    actual="$(sha256_of "$archive")"
    [ "$expected" = "$actual" ] || die "checksum mismatch for $base"
    install -d "$DEST"
    tar -xzf "$archive" -C "$DEST" --no-same-owner
    dir="${base%.tar.gz}"
    [ -d "$DEST/$dir" ] || die "archive did not extract to $dir"
    printf '%s\n' "$DEST/$dir"
}

cli_root="$(fetch_one "$CLI_TARBALL")"
env_root="$(fetch_one "$ENV_TARBALL")"

python3 "$ROOT/scripts/lib/verify_release_manifest.py" --kind cli \
    --root "$cli_root" --archive "$CLI_TARBALL" --version "$VERSION" --release
python3 "$ROOT/scripts/lib/verify_release_manifest.py" --kind env \
    --root "$env_root" --archive "$ENV_TARBALL" --version "$VERSION"

python3 - "$ROOT" "$cli_root" "$env_root" "$CLI_TARBALL" "$ENV_TARBALL" <<'PY'
import hashlib
import json
import sys
from pathlib import Path

root, cli_root, env_root, cli_archive, env_archive = sys.argv[1:]

def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()

cli = json.loads((Path(cli_root) / "manifest.json").read_text())
env = json.loads((Path(env_root) / "manifest.json").read_text())
if cli["version"] != env["version"]:
    raise SystemExit(
        f"asset versions differ: cli {cli['version']} env {env['version']}"
    )
payload = {
    "version": env["version"],
    "cli": {
        "root": str(Path(cli_root).resolve()),
        "archive": str(Path(cli_archive).resolve()),
        "sha256": sha256(cli_archive),
        "commit": cli["commit"],
        "build_id": cli["build_id"],
    },
    "env": {
        "root": str(Path(env_root).resolve()),
        "archive": str(Path(env_archive).resolve()),
        "sha256": sha256(env_archive),
        "dev_platform_commit": env["dev_platform_commit"],
    },
}
Path(root, "inputs", "release.json").write_text(
    json.dumps(payload, indent=2, sort_keys=True) + "\n"
)
print(f"release assets ready: version {env['version']}")
PY
