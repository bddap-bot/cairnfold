#!/usr/bin/env python3
"""crate_notices.py OUT CARGO.LOCK [REPOSITORY_OR_CRATE=TEXT]... < cargo metadata

Copies each registry crate's licence files to OUT/<name>-<version>/; a crate publishing none takes the text named for
its repository or its name. OUT/SOURCES.txt names each crate's crates.io archive and checksum."""
import json
import pathlib
import re
import shutil
import sys
import tomllib

out = pathlib.Path(sys.argv[1])
lock = {(p["name"], p["version"]): p.get("checksum") for p in tomllib.loads(pathlib.Path(sys.argv[2]).read_text())["package"]}
texts = dict(a.split("=", 1) for a in sys.argv[3:])
sources = []
for p in sorted(json.load(sys.stdin)["packages"], key=lambda p: (p["name"], p["version"])):
    if p["source"] is None:
        continue
    found = [f for f in pathlib.Path(p["manifest_path"]).parent.iterdir()
             if re.match(r"(?i)(license|copying|copyright|notice)([._-]|$)", f.name)]
    if not found:
        text = texts.get(p["repository"] or "") or texts.get(p["name"])
        if not text:
            sys.exit(f"crate_notices: {p['name']} {p['version']} publishes no licence text and none is pinned for it")
        found = [pathlib.Path(text)]
    d = out / f"{p['name']}-{p['version']}"
    d.mkdir(parents=True)
    for f in found:
        shutil.copy(f, d / re.sub(r"^[0-9a-f]{64}-", "", f.name))
    sources.append(f"{p['name']} {p['version']} ({p['license']})\nhttps://crates.io/api/v1/crates/{p['name']}/{p['version']}/download\n"
                   f"SHA256 {lock[(p['name'], p['version'])]}\n")
(out / "SOURCES.txt").write_text("".join(sources))
