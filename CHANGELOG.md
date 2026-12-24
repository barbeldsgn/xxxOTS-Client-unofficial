# 📋 Changelog — xxxOTS-Client-unofficial

<!-- WIKI_STATUS:START -->
> 📚 **Ostatnia aktualizacja BarbelWiki:** `2026-12-23`
<!-- WIKI_STATUS:END -->

---

## `v0.0.1` [2026-12-23]

**Pierwsze wydanie bazowe `xxxOTS-Client-unofficial`**

## ✨ Nowości

### 📚 Biblioteka `BarbelWiki` (Lua)
* Dodano moduł `barbel_mods/barbel_wiki/` z mechanizmem **lazy-loading**, pamięcią podręczną (`cache`) oraz globalnym API `BarbelWiki`.
* Wygenerowano **27 modułów danych** (`modules/`) oraz podgrupy tematyczne (`groups/`: `bosses`, `monsters`, `equipment`, `weapons`, `npcs`) na podstawie `wiki-data.js`.
* Dodano zestaw gotowych helperów w `barbel_wiki.lua` (m.in. `getMonster`, `getBoss`, `getBestElement`, `isImmuneTo`, `getItem`, `getEquipment`, `getBisSet`, `getBossieroPoolByBoss`, `getHuntingTask`, `getKuzniaSpot`).

### 🧪 Baza składników Imbuements (`Astral Sources`)
* Dodano stały moduł `barbel_wiki/custom/astral-sources-info.lua` z **72 składnikami** do imbuementów (*creature products*).
* Podpięto moduł w `barbel_wiki.lua` (`CUSTOM_MODULES` / `CUSTOM_ALIASES`) wraz z szybkim indeksem po nazwie (`BarbelWiki.getAstralSource` / `BarbelWiki.getAstralSources`), odpornym na nadpisywanie podczas synchronizacji wiki.

### 🧩 Punkt startowy klienta
* Skonfigurowano `xxxotsrc.lua` oraz `barbel_mods/loader.lua` jako czystą bazę pod ładowanie modułów OTClienta.

---

## 🤖 Automatyzacja i Delta Updates
* **Auto-Sync Wiki (co 30 min)** — dodano workflow `.github/workflows/sync_wiki.yml` oraz skrypt `.github/scripts/sync_wiki.py` pobierający dane z `https://xxxots.pl/index.php/wiki` i automatycznie podbijający wersję `Z+1` wyłącznie przy wykryciu zmian.
* **Delta `mods-manifest.json`** — dodano generator `.github/scripts/build_manifest.py` tworzący listę plików z sumami kontrolnymi **SHA-256** pod aktualizacje różnicowe w [xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial).
* **Auto-Release z changeloga** — dodano workflow `.github/workflows/release_mods.yml` obsługujący automatyczne wydania po dodaniu `changelogs/changelog-vX.Y.Z.md` oraz ręczne podbijanie wersji (`patch` / `minor` / `major`).
