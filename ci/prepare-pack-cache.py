#!/usr/bin/env python3
"""Pre-populate pack cache for packages not needed by the book build."""

import pathlib
import tomllib

HOME = pathlib.Path.home()
STATE_DIR = HOME / ".local" / "state" / "pack"
CACHE_DIR = HOME / ".cache" / "pack"
ALLOWLIST = {"katla", "collie", "idrall"}


def main() -> None:
    config = tomllib.loads((STATE_DIR / "pack.toml").read_text())
    collection = config["collection"]
    db_file = STATE_DIR / "db" / f"{collection}.toml"
    packages = tomllib.loads(db_file.read_text())["db"]

    for name, info in packages.items():
        if name in ALLOWLIST:
            continue
        if info.get("type") != "github":
            continue
        ipkg = info.get("ipkg")
        commit = info.get("commit")
        if not ipkg or not commit:
            continue
        path = CACHE_DIR / name / commit / ipkg
        if path.exists():
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        content = f"package {name}\n\n"
        content += "-- placeholder for unused package\n"
        path.write_text(content)


if __name__ == "__main__":
    main()
