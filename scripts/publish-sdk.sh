#!/usr/bin/env bash
# Dry-run publication of a packaged scenario SDK.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$ROOT/scripts/lib/common.sh"

SCENARIO="${SCENARIO:-hello}"
SDK_VERSION="${RHETSIM_SDK_PACKAGE_VERSION:-0.0.1}"
REPO="${REPO:-hetworld/rhetsim-software-dev-platform}"
while [ $# -gt 0 ]; do
    case "$1" in
        --scenario) SCENARIO="$2"; shift 2 ;;
        --scenario=*) SCENARIO="${1#*=}"; shift ;;
        --sdk-version) SDK_VERSION="$2"; shift 2 ;;
        --sdk-version=*) SDK_VERSION="${1#*=}"; shift ;;
        --repo) REPO="$2"; shift 2 ;;
        --repo=*) REPO="${1#*=}"; shift ;;
        --help|-h)
            echo "usage: $0 [--scenario NAME] [--sdk-version VER] [--repo OWNER/REPO]"
            exit 0
            ;;
        *) die "unknown argument: $1" ;;
    esac
done

require_file "$INPUTS_DIR/release.json"
require_cmd python3 sha256sum

version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$INPUTS_DIR/release.json")"
# The instance is recorded in the built env state.
instance="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["instance"])' "$WORK_DIR/env-$version/state.json")"
pkg_name="rhetsim-$instance-env$version-sdk-$SCENARIO-v$SDK_VERSION"
archive="$DIST_DIR/$pkg_name.tar.gz"
require_file "$archive"
require_file "$archive.sha256"
manifest="$DIST_DIR/$pkg_name/manifest.json"
require_file "$manifest"

tag="$instance-sdk-$SCENARIO-v$SDK_VERSION"
software_commit="$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || printf 'unknown')"
cmd=(gh release create "$tag" "$archive" "$archive.sha256"
     --repo "$REPO"
     --target "$software_commit"
     --title "RhetSim SDK $instance/$SCENARIO v$SDK_VERSION (env $version)"
     --notes "Scenario SDK from env $version. See manifest.json for components, checksums and provenance.")
log "dry run; would execute:"
printf '  %q' "${cmd[@]}"
printf '\n'
log "rerun manually after gh auth login; this script never publishes"
