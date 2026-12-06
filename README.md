# RhetSim Software Development Platform

Scenario SDK assembly and software development on top of RhetSim.

This repository consumes two release assets from `rhetsim-dev-platform`:

- `rhetsim-cli-<version>-<arch>.tar.gz` (from `hetworld/rhetsim`): the
  simulator binary and its manifest;
- `rhetsim-sdk-env-<version>.tar.gz` (from `rhetsim-dev-platform`): the env
  definitions, build recipes, reference platforms and per-instance resource
  references.

It builds the SDK development environment, develops scenarios and publishes
scenario SDKs named
`rhetsim-<instance>-env<env-version>-sdk-<scenario>-v<sdk-version>.tar.gz`.

## Layout

```text
scripts/        fetch, build, package and publish orchestration
scenarios/      scenario sources and examples (hello)
schemas/        SDK manifest schema
docs/           layout and contract notes
inputs/         fetched release assets (gitignored)
work/           extracted env and built instances (gitignored)
dist/           packaged SDK bundles (gitignored)
logs/           local loop evidence (gitignored)
```

## Local loop

The local loop runs entirely offline from locally produced release assets:

```bash
./scripts/tests/local-loop.sh \
  --rhetsim-tarball /path/to/rhetsim-cli-0.3.0-x86_64.tar.gz \
  --env-tarball /path/to/rhetsim-sdk-env-0.3.0.tar.gz
```

It verifies both assets, builds the SDK development environment with the
env-provided recipes (the downloaded simulator is used as `RHETSIM_CLI`),
compiles and boots the `hello` scenario, packages
`rhetsim-riscv-virt-env0.3.0-sdk-hello-v0.0.1.tar.gz` and dry-runs publication.

Real GitHub releases require authentication and an explicit request; the
scripts never push or create releases on their own.

## First SDK

- instance: `riscv-virt`
- scenario: `hello`
- env version: `0.3.0`
- SDK version: `0.0.1`

Kernel and rootfs images are built by scenarios, not shipped inside the SDK.
