#!/usr/bin/env python3
import argparse
import hashlib
import json
import re
from pathlib import Path
from urllib.parse import quote


def read_wiki_generated(manifest_lua: Path) -> str:
    if not manifest_lua.is_file():
        return "unknown"
    text = manifest_lua.read_text(encoding="utf-8", errors="ignore")
    m = re.search(r'generated\s*=\s*"([^"]+)"', text)
    return m.group(1) if m else "unknown"


def main():
    p = argparse.ArgumentParser(description="Buduje delta mods-manifest.json dla launchera")
    p.add_argument("--repo", required=True, help="owner/repo")
    p.add_argument("--tag", required=True, help="np. v1.1.1")
    p.add_argument("--out", default="mods-manifest.json", help="Plik wyjsciowy JSON")
    args = p.parse_args()

    raw_base = f"https://raw.githubusercontent.com/{args.repo}/{args.tag}"
    candidates = []

    rc = Path("xxxotsrc.lua")
    if rc.is_file():
        candidates.append(rc)

    mods_root = Path("barbel_mods")
    if mods_root.is_dir():
        for path in sorted(mods_root.rglob("*")):
            if not path.is_file():
                continue
            name = path.name
            if name.startswith(".") or name.lower().endswith((".py", ".bak", ".md")):
                continue
            candidates.append(path)

    files = []
    total_size = 0
    for path in candidates:
        rel = path.as_posix()
        raw = path.read_bytes()
        size = len(raw)
        total_size += size
        files.append({
            "path": rel,
            "sha256": hashlib.sha256(raw).hexdigest(),
            "size": size,
            "url": f"{raw_base}/{quote(rel)}",
        })

    payload = {
        "version": args.tag.lstrip("v"),
        "tag": args.tag,
        "wikiGenerated": read_wiki_generated(Path("barbel_mods/barbel_wiki/manifest.lua")),
        "fileCount": len(files),
        "totalSize": total_size,
        "files": files,
    }

    Path(args.out).write_text(
        json.dumps(payload, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(f"[build_manifest] {args.tag}: {len(files)} plikow ({total_size} B) -> {args.out}")


if __name__ == "__main__":
    main()
