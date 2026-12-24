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


def update_readme(readme_path: Path, latest_ver: tuple[int, int, int], latest_ch: Path, full_ch: Path) -> None:
    if not readme_path.is_file():
        print(f"[merge_changelog] Pominieto README: brak pliku {readme_path}")
        return

    norm_tag = f"v{latest_ver[0]}.{latest_ver[1]}.{latest_ver[2]}"
    ch_rel = latest_ch.as_posix().lstrip("./")
    ch_name = latest_ch.name
    full_ch_rel = full_ch.as_posix().lstrip("./")

    original = readme_path.read_text(encoding="utf-8")
    text = original

    # 1. Tytul: # xxxOTS-Client-unofficial — `vX.Y.Z`
    text = re.sub(
        r"(#\s+xxxOTS-Client-unofficial\s+—\s+`)v\d+\.\d+\.\d+(`)",
        rf"\g<1>{norm_tag}\g<2>",
        text,
    )

    # 2. Kafelek Wersja
    text = re.sub(
        r"(img\.shields\.io/badge/Wersja-)v\d+\.\d+\.\d+(-)",
        rf"\g<1>{norm_tag}\g<2>",
        text,
    )

    # 3. Kafelek Changelog + link do najnowszej wersji
    text = re.sub(
        r"(\[!\[Changelog\]\(https://img\.shields\.io/badge/Changelog-)v\d+\.\d+\.\d+([^)]*\)\]\()[^)]+(\))",
        rf"\g<1>{norm_tag}\g<2>{ch_rel}\g<3>",
        text,
    )

    # 4. Szybki skrot "Pelny Changelog" -> glowny CHANGELOG.md
    if full_ch.is_file():
        text = re.sub(
            r"(\[📋\s*Pełny Changelog\]\()[^)]+(\))",
            rf"\g<1>{full_ch_rel}\g<2>",
            text,
        )

    # 5. Naglowek sekcji funkcji: ## ✨ Najważniejsze elementy (`vX.Y.Z`)
    text = re.sub(
        r"(##\s+✨\s+Najważniejsze elementy\s+\(`)v\d+\.\d+\.\d+(`\))",
        rf"\g<1>{norm_tag}\g<2>",
        text,
    )

    # 6. Dolna tabela: link do pliku konkretnej wersji + numer wersji w opisie
    text = re.sub(
        r"(\*\*\[`)[^`]*?changelog-v\d+\.\d+\.\d+\.md(`\]\()[^)]+(\)\*\*)",
        rf"\g<1>{ch_name}\g<2>{ch_rel}\g<3>",
        text,
        flags=re.IGNORECASE,
    )
    text = re.sub(
        r"(lista zmian w wersji \*\*`)v\d+\.\d+\.\d+(`\*\*)",
        rf"\g<1>{norm_tag}\g<2>",
        text,
    )

    if text == original:
        print(f"[merge_changelog] {readme_path} jest juz aktualny ({norm_tag}).")
        return

    readme_path.write_text(text, encoding="utf-8")
    print(f"[merge_changelog] Zaktualizowano {readme_path} -> {norm_tag} ({ch_rel})")


def main():
    parser = argparse.ArgumentParser(description="Laczy pliki CHANGELOG-vX.Y.Z.md w CHANGELOG.md i aktualizuje README.md")
    parser.add_argument("--out", default="CHANGELOG.md", help="Sciezka pliku wyjsciowego changeloga")
    parser.add_argument("--readme", default="README.md", help="Sciezka pliku README.md")
    parser.add_argument("--no-readme", action="store_true", help="Pomin aktualizacje README.md")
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
    out_path = Path(args.out)
    output = header + "\n\n---\n\n".join(sections) + "\n"
    out_path.write_text(output, encoding="utf-8")
    print(f"[merge_changelog] Polaczono {len(sections)} plikow -> {out_path}")

    if not args.no_readme:
        latest_ver, latest_path = changelogs[0]
        update_readme(Path(args.readme), latest_ver, latest_path, out_path)


if __name__ == "__main__":
    main()
