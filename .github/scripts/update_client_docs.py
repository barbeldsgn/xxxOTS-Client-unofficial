#!/usr/bin/env python3
import argparse
import re
import subprocess
from pathlib import Path

START_MARKER = "<!-- WIKI_STATUS:START -->"
END_MARKER = "<!-- WIKI_STATUS:END -->"


def read_wiki_date(manifest_lua: Path) -> str:
    if manifest_lua.is_file():
        text = manifest_lua.read_text(encoding="utf-8", errors="ignore")
        m = re.search(r'generated\s*=\s*"([^"]+)"', text)
        if m:
            return m.group(1).strip()
    try:
        date = subprocess.check_output(
            ["git", "log", "-1", "--format=%cs", "--", "barbel_mods/barbel_wiki"],
            text=True,
        ).strip()
        if date:
            return date
    except Exception:
        pass
    return "brak danych"


def get_latest_tag() -> str:
    try:
        out = subprocess.check_output(
            ["git", "tag", "--list", "v*.*.*", "--sort=-v:refname"], text=True
        ).splitlines()
        for t in out:
            t = t.strip()
            if re.match(r"^v\d+\.\d+\.\d+$", t):
                return t
    except Exception:
        pass
    return "v0.0.1"


def build_readme_block(wiki_date: str, tag: str) -> str:
    return (
        f"{START_MARKER}\n"
        f"> 📚 **Ostatnia aktualizacja BarbelWiki:** `{wiki_date}` &nbsp;·&nbsp; **Wersja:** `{tag}` &nbsp;·&nbsp; **[Changelog](CHANGELOG.md)**\n"
        f"{END_MARKER}"
    )


def build_changelog_block(wiki_date: str) -> str:
    return (
        f"{START_MARKER}\n"
        f"> 📚 **Ostatnia aktualizacja BarbelWiki:** `{wiki_date}`\n"
        f"{END_MARKER}"
    )


def upsert_status_block(text: str, block: str, fallback_after_h1: bool = False) -> str:
    pattern = re.compile(
        rf"{re.escape(START_MARKER)}.*?{re.escape(END_MARKER)}",
        re.DOTALL,
    )
    if pattern.search(text):
        return pattern.sub(block, text, count=1)
    if fallback_after_h1:
        m = re.search(r"^# [^\n]+\n", text, re.MULTILINE)
        if m:
            pos = m.end()
            return text[:pos] + "\n" + block + "\n" + text[pos:]
    return text


def update_readme(readme_path: Path, tag: str, block: str) -> None:
    if not readme_path.is_file():
        return
    orig = readme_path.read_text(encoding="utf-8")
    t = orig

    t = re.sub(r"(# xxxOTS-Client-unofficial — `)v\d+\.\d+\.\d+(`)", rf"\g<1>{tag}\g<2>", t)
    t = re.sub(r"(badge/Wersja-)v\d+\.\d+\.\d+(-)", rf"\g<1>{tag}\g<2>", t)
    t = re.sub(
        r"(badge/Changelog-)v\d+\.\d+\.\d+(-[^)]+\)\]\()[^)]+(\))",
        rf"\g<1>{tag}\g<2>CHANGELOG.md\g<3>",
        t,
    )
    t = re.sub(r"(\[📋 Pełny Changelog\]\()[^)]+(\))", r"\g<1>CHANGELOG.md\g<2>", t)
    t = re.sub(r"(## ✨ Najważniejsze elementy \(`)v\d+\.\d+\.\d+(`\))", rf"\g<1>{tag}\g<2>", t)
    t = re.sub(
        r"^\| 📋 \*\*\[`CHANGELOG[^\n]*\|$",
        f"| 📋 **[`CHANGELOG.md`](CHANGELOG.md)** | Pełna historia zmian (aktualna wersja: **`{tag}`**) |",
        t,
        flags=re.MULTILINE,
    )
    t = upsert_status_block(t, block, fallback_after_h1=False)

    if t != orig:
        readme_path.write_text(t, encoding="utf-8")
        print(f"[update_client_docs] Zaktualizowano {readme_path} ({tag})")


def update_changelog(changelog_path: Path, block: str) -> None:
    if not changelog_path.is_file():
        return
    orig = changelog_path.read_text(encoding="utf-8")
    t = upsert_status_block(orig, block, fallback_after_h1=True)
    if t != orig:
        changelog_path.write_text(t, encoding="utf-8")
        print(f"[update_client_docs] Odświeżono datę BarbelWiki w {changelog_path}")


def main() -> None:
    p = argparse.ArgumentParser(description="Aktualizuje README.md oraz datę Wiki w CHANGELOG.md")
    p.add_argument("--tag", default="", help="Aktualny tag release, np. v0.0.2")
    p.add_argument("--readme", default="README.md")
    p.add_argument("--changelog", default="CHANGELOG.md")
    p.add_argument("--manifest", default="barbel_mods/barbel_wiki/manifest.lua")
    args = p.parse_args()

    tag = args.tag.strip() or get_latest_tag()
    wiki_date = read_wiki_date(Path(args.manifest))

    update_readme(Path(args.readme), tag, build_readme_block(wiki_date, tag))
    update_changelog(Path(args.changelog), build_changelog_block(wiki_date))


if __name__ == "__main__":
    main()
