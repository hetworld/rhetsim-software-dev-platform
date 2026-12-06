#!/usr/bin/env bash
# Compile and boot the hello scenario on the built SDK environment.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$ROOT/scripts/lib/common.sh"

SCENARIO="${SCENARIO:-hello}"
STEPS="${SCENARIO_STEPS:-4000000000}"
BOOT_TIMEOUT="${SCENARIO_BOOT_TIMEOUT:-300}"
while [ $# -gt 0 ]; do
    case "$1" in
        --scenario) SCENARIO="$2"; shift 2 ;;
        --scenario=*) SCENARIO="${1#*=}"; shift ;;
        --steps) STEPS="$2"; shift 2 ;;
        --steps=*) STEPS="${1#*=}"; shift ;;
        --timeout) BOOT_TIMEOUT="$2"; shift 2 ;;
        --timeout=*) BOOT_TIMEOUT="${1#*=}"; shift ;;
        --help|-h)
            echo "usage: $0 [--scenario NAME] [--steps N] [--timeout SEC]"
            exit 0
            ;;
        *) die "unknown argument: $1" ;;
    esac
done

require_file "$INPUTS_DIR/release.json"
require_cmd python3 make cpio timeout file

version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$INPUTS_DIR/release.json")"
state="$WORK_DIR/env-$version/state.json"
require_file "$state"
instance="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["instance"])' "$state")"
ws="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["instance_workspace"])' "$state")"
cli="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["rhetsim_cli"])' "$state")"
sysroot="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sysroot"])' "$state")"
require_dir "$ROOT/scenarios/$SCENARIO"
require_file "$ws/bin/platform.toml"

work="$(dirname "$state")/scenario-$SCENARIO"
rm -rf "$work"
mkdir -p "$work/overlay"

make -C "$ROOT/scenarios/$SCENARIO" \
    CC="$sysroot/bin/musl-gcc" SDK_ROOT="$ROOT" OUT="$work/hello" >/dev/null
file "$work/hello" | grep -q 'ELF 64-bit LSB.*RISC-V' ||
    die "scenario did not build as a RISC-V ELF"

cp -f "$ROOT/scenarios/$SCENARIO/init" "$work/overlay/init"
cp -f "$work/hello" "$work/overlay/hello"
chmod 0755 "$work/overlay/init" "$work/overlay/hello"
(
    cd "$work/overlay"
    find . -print0 | cpio --null -o --format=newc --owner=0:0 --quiet
) >"$work/overlay.cpio"
cat "$ws/bin/initramfs.cpio" "$work/overlay.cpio" >"$work/initrd.cpio"

set +e
timeout "$BOOT_TIMEOUT" "$cli" "$ws/bin/platform.toml" \
    --firmware "$ws/bin/fw_jump.bin" --kernel "$ws/bin/Image" \
    --initrd "$work/initrd.cpio" --dtb "$ws/bin/riscv-virt.dtb" \
    --batch --steps "$STEPS" >"$work/boot.log" 2>&1
rc=$?
set -e
if ! grep -aq 'hello from rhetsim sdk' "$work/boot.log"; then
    tail -30 "$work/boot.log" >&2 || true
    die "guest did not print the scenario output (exit $rc)"
fi
grep -aq 'RHETSIM_SCENARIO_OK' "$work/boot.log" ||
    die "guest did not signal scenario completion"
grep -aq 'guest poweroff requested' "$work/boot.log" ||
    die "guest did not power off through the test finisher"
log "scenario $SCENARIO booted and powered off: $work/boot.log"
