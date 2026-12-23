#!/usr/bin/env python3
import argparse
import re
from pathlib import Path

VER_RE = re.compile(r"^changelog-v(\d+)\.(\d+)\.(\d+)\.md$", re.IGNORECASE)


def find_changelogs() -> list[tuple[tuple[int, int, int], Path]]:
    found: dict[tuple[int, int, int], Path] = {}
    search_dirs = [Path("."), Path("changelogs")]

    for directory in search_dirs:
        if not directory.is_dir():
            continue
        for path in sorted(directory.iterdir()):
            if not path.is_file():
                continue
            match = VER_RE.match(path.name)
            if match:
                ver = tuple(map(int, match.groups()))
                # Jesli ta sama wersja jest w root i w changelogs/, wygrywa changelogs/
                found[ver] = path

    return sorted(found.items(), key=lambda item: item[0], reverse=True)


def normalize_section(ver: tuple[int, int, int], raw_text: str) -> str:
    ver_str = f"{ver[0]}.{ver[1]}.{ver[2]}"
    lines = raw_text.strip().splitlines()
    if not lines:
        return f"## v{ver_str}\n\nBrak opisu zmian."

    first = lines[0].strip()
    if first.startswith("# ") and not first.startswith("## "):
        if ver_str in first:
            # Zamien H1 z numerem wersji na H2, zeby pasowalo pod glowne # Changelog
            lines[0] = "#" + first
        else:
            # Usun ogolny naglowek typu "# Changelog"
            lines = lines[1:]
            while lines and not lines[0].strip():
                lines.pop(0)

    body = "\n".join(lines).strip()
    has_ver_heading = bool(re.search(rf"^##\s+.*{re.escape(ver_str)}", body, re.MULTILINE))
    if not has_ver_heading:
        body = f"## v{ver_str}\n\n{body}"

    return body


def main():
    parser = argparse.ArgumentParser(description="Laczy pliki CHANGELOG-vX.Y.Z.md w jeden CHANGELOG.md")
    parser.add_argument("--out", default="CHANGELOG.md", help="Sciezka pliku wyjsciowego")
    args = parser.parse_args()

    changelogs = find_changelogs()
    if not changelogs:
        print("[merge_changelog] Nie znaleziono zadnych plikow CHANGELOG-vX.Y.Z.md.")
        return

    sections = []
    for ver, path in changelogs:
        text = path.read_text(encoding="utf-8")
        sections.append(normalize_section(ver, text))

    header = (
        "# 📋 Changelog — xxxOTS-Client-unofficial\n\n"
        "> Plik generowany automatycznie z historii wydań (najnowsze wersje na górze).\n\n"
        "---\n\n"
    )
    output = header + "\n\n---\n\n".join(sections) + "\n"
    Path(args.out).write_text(output, encoding="utf-8")
    print(f"[merge_changelog] Polaczono {len(sections)} plikow -> {args.out}")


if __name__ == "__main__":
    main()
