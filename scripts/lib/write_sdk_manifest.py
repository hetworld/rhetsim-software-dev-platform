#!/usr/bin/env python3
"""Write manifest.json for a scenario SDK bundle."""
import argparse
import configparser
import hashlib
import json
from pathlib import Path


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def artifacts(root: Path, manifest_path: Path) -> list:
    entries = []
    for path in sorted(root.rglob("*")):
        if not path.is_file() or path == manifest_path:
            continue
        entries.append(
            {
                "path": path.relative_to(root).as_posix(),
                "sha256": sha256(path),
                "size": path.stat().st_size,
            }
        )
    return entries


def load_versions(path: Path) -> dict:
    parser = configparser.ConfigParser(interpolation=None)
    parser.read(path, encoding="utf-8")
    components = {}
    for section in parser.sections():
        if not section.startswith("components."):
            continue
        name = section.split(".", 1)[1]
        components[name] = {
            key: value.strip().strip('"').strip("'")
            for key, value in parser.items(section)
        }
    return components


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", required=True)
    parser.add_argument("--env-version", required=True)
    parser.add_argument("--sdk-version", required=True)
    parser.add_argument("--instance", required=True)
    parser.add_argument("--scenario", required=True)
    parser.add_argument("--created", required=True)
    parser.add_argument("--source-date-epoch", type=int, required=True)
    parser.add_argument("--dev-platform-commit", required=True)
    parser.add_argument("--rhetsim-commit", required=True)
    parser.add_argument("--cli-build-id", required=True)
    parser.add_argument("--software-commit", required=True)
    parser.add_argument("--versions", required=True)
    args = parser.parse_args()

    root = Path(args.root).resolve()
    manifest_path = root / "manifest.json"
    payload = {
        "schema_version": 1,
        "name": "rhetsim-sdk",
        "version": args.sdk_version,
        "env_version": args.env_version,
        "sdk_version": args.sdk_version,
        "created": args.created,
        "source_date_epoch": args.source_date_epoch,
        "instance": args.instance,
        "scenario": args.scenario,
        "provenance": {
            "dev_platform_commit": args.dev_platform_commit,
            "rhetsim_commit": args.rhetsim_commit,
            "rhetsim_cli_build_id": args.cli_build_id,
            "software_platform_commit": args.software_commit,
        },
        "components": load_versions(Path(args.versions)),
        "artifacts": artifacts(root, manifest_path),
        "licenses": {
            "rhetsim": "Apache-2.0",
            "linux": "GPL-2.0-only",
            "opensbi": "BSD-2-Clause",
            "busybox": "GPL-2.0-only",
            "musl": "MIT",
        },
        "copyright": "Copyright 2026 OpenFunTech",
        "community": "HetWorld (https://github.com/hetworld)",
        "source_availability": (
            "Component sources and exact refs are listed in components. "
            "The env asset and its manifest record external-resource "
            "references and checksums. Produced from rhetsim-dev-platform "
            f"commit {args.dev_platform_commit}."
        ),
    }
    manifest_path.write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n")
    print(manifest_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
