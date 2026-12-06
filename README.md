# RhetSim Software Development Platform

Scenario SDK assembly and software development on top of RhetSim.

This repository is the software half of the two-repository chain:

- `rhetsim-dev-platform` publishes the simulator binary
  (`rhetsim-cli-<version>-<arch>.tar.gz`, hosted on `hetworld/rhetsim`) and
  the SDK env asset (`rhetsim-sdk-env-<version>.tar.gz`: env definitions,
  build recipes, reference platforms and per-instance resource references).
- This repository consumes those assets, builds the SDK development
  environment with the env recipes and the **downloaded** simulator
  (`RHETSIM_CLI`), develops scenarios, and packages/publishes scenario SDKs
  named `rhetsim-<instance>-env<env-version>-sdk-<scenario>-v<sdk-version>.tar.gz`.

The simulator is never built here; the env recipes only build the guest
software (OpenSBI/Linux/initramfs) around the downloaded binary.

## Status

- The offline local loop is verified: fetch assets → build env → boot
  `hello` → package → verify → dry-run publish.
- The first SDK is `riscv-virt` / `hello`, env `0.3.0`, SDK `0.0.1`.
- Actual GitHub releases require `gh auth login` and an explicit user
  request; this repository's scripts never push or create releases.

## Prerequisites

- Python 3.8+, `git`, `make`, `tar`, `gzip`, `sha256sum`, `cpio`, `file`,
  `od`, `cmp`, `timeout`.
- The host build tools used by the env recipes for OpenSBI/Linux:
  `gcc`, `bison`, `flex`, `bc`, `libssl-dev`, `libelf-dev`,
  `device-tree-compiler`, `riscv64-linux-gnu-{gcc,ar,objcopy,nm}`,
  `rsync` and `pkg-config`. The simulator's libslirp dependency is not
  needed because the simulator is downloaded, not built.
- A soft-float musl sysroot (`rv64ima/lp64`). The local workflow reuses the
  dev-platform cache via `--source-cache` / `--shared-cache` (defaults point
  at a local dev-platform checkout). A fresh environment can build it with
  the env's `tools/toolchain/build-toolchain.sh` (requires musl and GCC
  sources).
- Optional: the dev-platform container image provides the build tools and
  the musl toolchain; pass the host cache paths explicitly when using it.

## Quick start

```bash
# Assets can be passed explicitly, or left to the local dev-platform dist.
./run.sh fetch \
  --rhetsim-tarball /path/to/rhetsim-cli-0.3.0-x86_64.tar.gz \
  --env-tarball /path/to/rhetsim-sdk-env-0.3.0.tar.gz

./run.sh build                       # build the SDK components/environment
./run.sh components                  # list buildable/provided components
./run.sh build riscv-virt kernel     # rebuild one component only
./run.sh scenario --scenario hello   # compile, boot and verify the scenario
./run.sh package --sdk-version 0.0.1 # package the scenario SDK
./run.sh publish                     # dry-run the GitHub release
```

`./run.sh test` runs the whole chain (the local release loop) and writes
evidence under `logs/local-loop/`.

## Command entry

`./run.sh` is a thin dispatcher over `scripts/`; arguments are passed
through, and `./run.sh <command> --help` shows the underlying usage.

| Command | Script | Purpose |
|---|---|---|
| `fetch` | `scripts/fetch-release.sh` | verify and extract the CLI/env assets |
| `build [<instance> [<component>]]` | `scripts/build-component.sh` / `scripts/build-env.sh` | build all or one component |
| `components` | `scripts/build-component.sh --list` | list buildable/provided components |
| `scenario` (`build-scenario`) | `scripts/build-scenario.sh` | compile and boot a scenario |
| `package` | `scripts/package-sdk.sh` | package the scenario SDK |
| `publish` | `scripts/publish-sdk.sh` | dry-run the SDK release |
| `test` (`loop`) | `scripts/tests/local-loop.sh` | run the local release loop |

This repository-level entry is separate from the `run.sh` inside a packaged
SDK bundle: the bundle's entry sets `RHETSIM_CLI`/`RHETSIM_SRC` and execs the
env-provided `build.sh`.

## Components

`./run.sh components` (or `./run.sh build --list`) prints the catalog:

| Component | Kind | Product |
|---|---|---|
| `all` | build | whole env: CLI, OpenSBI, Image, initramfs |
| `simulator` | downloaded | `inputs/<cli>/rhetsim-cli` (not built here) |
| `opensbi` | build | `<instance>/bin/fw_jump.bin` (riscv-virt) |
| `kernel` | build | `<instance>/bin/Image` |
| `initramfs` | staged | `<instance>/bin/initramfs.cpio` (prebuilt + NPU overlay) |
| `toolchain` | provided | `<env>/toolchain/sysroot` (shared cache) |
| `scenario` | separate | built by `./run.sh scenario` |

`kernel` and `opensbi` rebuild through the env's own scripts and
content-addressed caches. They do not relink the instance; run
`./run.sh build <instance> all` afterwards to install the new artifact.
`simulator`, `toolchain` and `initramfs` are verified/reported, not compiled.

## What each step does

- **fetch**: reads the `.sha256` files, verifies the archives and manifests,
  extracts them under `inputs/`, and writes `inputs/release.json` (versions,
  commits, build ids, roots).
- **build** (`env`): extracts the env asset to `work/env-<version>/`, links
  the source and shared caches, creates the `riscv-virt` instance, and runs
  the env `run.sh build` with `RHETSIM_CLI` pointing at the downloaded
  simulator. An optional second positional selects one component from the
  catalog (`kernel`, `opensbi`, ...). The selected musl sysroot and instance
  paths are recorded in `state.json`.
- **scenario**: compiles `scenarios/<scenario>` with the sysroot's
  `musl-gcc`, overlays `/init` plus the binary onto the env initramfs, boots
  with the downloaded CLI, and requires `hello from rhetsim sdk`,
  `RHETSIM_SCENARIO_OK` and `guest poweroff requested`.
- **package**: assembles
  `dist/rhetsim-<instance>-env<env>-sdk-<scenario>-v<sdk>/` with the
  simulator, sysroot, env, scripts, tools, platforms, scenario, `run.sh`,
  `build.sh`, `manifest.json` and checksums; the archive is deterministic
  (sorted tar, owner 0, fixed mtime, `gzip -n`).
- **publish**: prints the `gh release create` command for
  tag `<instance>-sdk-<scenario>-v<sdk>`; it never executes it.

## Local loop

The local loop runs offline from locally produced release assets:

```bash
./run.sh test \
  --rhetsim-tarball /path/to/rhetsim-cli-0.3.0-x86_64.tar.gz \
  --env-tarball /path/to/rhetsim-sdk-env-0.3.0.tar.gz
```

It verifies both assets, builds the SDK development environment, compiles
and boots `hello`, packages
`rhetsim-riscv-virt-env0.3.0-sdk-hello-v0.0.1.tar.gz`, verifies the
extracted bundle, and dry-runs publication. Evidence is written to
`logs/local-loop/local-loop.{json,md}`.

## SDK bundle

The packaged SDK contains:

```text
bin/rhetsim-cli           downloaded simulator
toolchain/sysroot/        soft-float musl toolchain
env/                      env definitions from the env asset
scripts/  tools/          build recipes
software/                 optional guest software from the env (e.g. NPU KMD)
platforms/                rhetsim reference manifests and DTBs
scenarios/<scenario>/     scenario source, makefile and init overlay
run.sh  build.sh          bundle entry (sets RHETSIM_CLI/RHETSIM_SRC)
LICENSE  NOTICE           Apache-2.0 text and copyright/community attribution
manifest.json             versions, components, checksums, provenance
```

Kernel and initramfs images are built by the env recipes at use time; the
bundle does not ship prebuilt images. See [`docs/layout.md`](docs/layout.md)
for the full contract.

## Layout

```text
run.sh            repository command entry
scripts/          fetch, build, package and publish orchestration
scenarios/        scenario sources and examples (hello)
schemas/          SDK manifest schema
docs/             layout and contract notes
inputs/           fetched release assets (gitignored)
work/             extracted env and built instances (gitignored)
dist/             packaged SDK bundles (gitignored)
logs/             local loop evidence (gitignored)
```

## Versioning

- The env version comes from the assets (`env/sdk.toml` in dev-platform);
  it identifies the environment contract.
- The SDK version is independent (`--sdk-version`, default `0.0.1`).
- The release tag is `<instance>-sdk-<scenario>-v<sdk-version>`; the asset is
  `rhetsim-<instance>-env<env-version>-sdk-<scenario>-v<sdk-version>.tar.gz`.

## Environment variables

| Variable | Used by | Meaning |
|---|---|---|
| `RHETSIM_SDK_VERSION` | fetch | env asset version (default `0.3.0`) |
| `RHETSIM_DEV_PLATFORM_RELEASES` | fetch | local dev-platform `workspace/dist/releases` |
| `RHETSIM_SOURCE_CACHE` | env | component source cache (default: local dev-platform `repos/`) |
| `RHETSIM_SHARED_CACHE` | env | build/toolchain cache (default: local dev-platform `workspace/shared`) |
| `RHETSIM_SDK_PACKAGE_VERSION` | package, publish | SDK version (default `0.0.1`) |
| `SCENARIO` | scenario, package, publish | scenario name (default `hello`) |
| `REPO` | publish | GitHub repository for the dry run |

## Documentation

- [`docs/layout.md`](docs/layout.md) — SDK bundle and repository entry contract.
- [`schemas/manifest.schema.json`](schemas/manifest.schema.json) —
  SDK manifest schema.
- `rhetsim-dev-platform` — env definitions, release assets and build
  documentation.

## License

Apache-2.0. Copyright 2026 OpenFunTech. RhetSim is developed in the
[HetWorld Community](https://github.com/hetworld); see [NOTICE](./NOTICE).
