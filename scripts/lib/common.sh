#!/usr/bin/env bash
# Shared helpers for the SDK software platform.

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
INPUTS_DIR="$ROOT/inputs"
WORK_DIR="$ROOT/work"
DIST_DIR="$ROOT/dist"
LOGS_DIR="$ROOT/logs"

log() { printf '\033[1;34m[%s]\033[0m %s\n' "$(basename "${BASH_SOURCE[1]}")" "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2; }
die() {
    printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2
    exit 1
}
require_cmd() { command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"; }
require_file() { [ -f "$1" ] || die "missing file: $1"; }
require_dir() { [ -d "$1" ] || die "missing directory: $1"; }
sha256_of() { sha256sum "$1" | awk '{print $1}'; }
