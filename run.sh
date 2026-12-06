#!/usr/bin/env bash
# RhetSim software development platform entry.
#
# This is a thin dispatcher over scripts/. It is not the SDK bundle's
# run.sh: a packaged SDK ships its own run.sh (from the env asset) that
# points RHETSIM_CLI/RHETSIM_SRC at the bundle and execs build.sh.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    cat <<'EOF'
usage: ./run.sh <command> [args]

Commands:
  fetch [opts]      fetch and verify the rhetsim-cli and env release assets
  build [<instance>] [opts]
                    build the SDK components/environment from the env asset
                    (alias: env)
  scenario [opts]   compile and boot a scenario
  package [opts]    package the scenario SDK
  publish [opts]    dry-run publication of the packaged SDK
  test [opts]       run the local release loop (fetch -> build -> scenario ->
                    package -> verify -> dry-run publish)
  help              show this help

Examples:
  ./run.sh fetch --rhetsim-tarball PATH --env-tarball PATH
  ./run.sh build
  ./run.sh build riscv-virt
  ./run.sh scenario --scenario hello
  ./run.sh package --sdk-version 0.0.1
  ./run.sh test --rhetsim-tarball PATH --env-tarball PATH

Options are passed through to the underlying script; use
`./run.sh <command> --help` for its detailed usage.
EOF
}

cmd="${1:-help}"
if [ $# -gt 0 ]; then
    shift
fi

case "$cmd" in
    fetch)
        exec "$ROOT/scripts/fetch-release.sh" "$@"
        ;;
    build|env|build-env)
        if [ -n "${1:-}" ] && [[ "$1" != -* ]]; then
            instance="$1"
            shift
            exec "$ROOT/scripts/build-env.sh" --instance "$instance" "$@"
        fi
        exec "$ROOT/scripts/build-env.sh" "$@"
        ;;
    scenario|build-scenario)
        exec "$ROOT/scripts/build-scenario.sh" "$@"
        ;;
    package)
        exec "$ROOT/scripts/package-sdk.sh" "$@"
        ;;
    publish)
        exec "$ROOT/scripts/publish-sdk.sh" "$@"
        ;;
    test|loop)
        if [ "${1:-}" = "local-loop" ]; then
            shift
        fi
        exec "$ROOT/scripts/tests/local-loop.sh" "$@"
        ;;
    help|-h|--help)
        usage
        ;;
    *)
        printf 'run.sh: unknown command: %s (try ./run.sh help)\n' "$cmd" >&2
        exit 2
        ;;
esac
