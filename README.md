<div align="center">

# xxxOTS-Client-unofficial — `v0.0.1`

**Nieoficjalny pakiet modów oraz automatycznie synchronizowana biblioteka danych `BarbelWiki` dla klienta XXXOTS**  
OTClient (Lua) &nbsp;·&nbsp; Auto-Sync Wiki (co 30 min) &nbsp;·&nbsp; Delta Updates (`SHA-256`)

<br>

[![Wersja](https://img.shields.io/badge/Wersja-v0.0.1-334155?style=for-the-badge&labelColor=0f172a)](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)
[![Najnowszy Release](https://img.shields.io/badge/Release-Pobierz-f59e0b?style=for-the-badge&labelColor=1f2937)](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)
[![Wiki Sync](https://img.shields.io/badge/Wiki%20Sync-co%2030%20min-10b981?style=for-the-badge&labelColor=1f2937)](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/actions)

[![Launcher](https://img.shields.io/badge/Launcher-xxxOTS--Launcher--unofficial-0284c7?style=for-the-badge&labelColor=0f172a&logo=github&logoColor=white)](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)
[![Manifest](https://img.shields.io/badge/Delta-mods--manifest.json-8b5cf6?style=for-the-badge&labelColor=1f2937)](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)

<br>

[📥 Najnowszy Release](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest) &nbsp;·&nbsp; [🚀 Pobierz Launcher](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial) &nbsp;·&nbsp; [🧩 API BarbelWiki](#-szybki-start-z-api-barbelwiki) &nbsp;·&nbsp; [📄 Licencja](LICENSE.md)

</div>

---

> [!WARNING]
> **Ważna informacja / Zastrzeżenie**
>
> To jest **nieoficjalny pakiet modów i danych klienta** dla serwera **XXXOTS**.
> - **Nie jestem twórcą ani członkiem administracji serwera XXXOTS.**
> - **Nie mam żadnego dostępu do plików serwerowych**, silnika serwera, bazy danych ani zaplecza administracyjnego.
> - Cały projekt działa wyłącznie **po stronie klienta** (folder `mods/`) i został **zvibecodowany** na podstawie publicznie dostępnych danych z wiki serwera oraz struktury OTClienta.
> - Używasz go na własną odpowiedzialność.
>
> **Powiązany projekt oraz oficjalne repozytoria XXXOTS (Naroxx):**  
> [![xxxOTS-Launcher-unofficial](https://img.shields.io/badge/barbeldsgn-xxxOTS--Launcher--unofficial-0284c7?style=flat-square&logo=github&logoColor=white)](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)
> [![Oficjalne repo XXXOTS Long](https://img.shields.io/badge/Naroxx-XXXOTS%20Long-d97706?style=flat-square&logo=github&logoColor=white)](https://github.com/Naroxx/xxxots)
> [![Oficjalne repo XXXOTS ULTRA](https://img.shields.io/badge/Naroxx-XXXOTS%20ULTRA-16a34a?style=flat-square&logo=github&logoColor=white)](https://github.com/Naroxx/xxxotsultra)

---

## 🔄 Delta Updates & Auto-Sync Wiki

System został zaprojektowany tak, aby gracz pobierał **wyłącznie zmienione pliki**, bez ściągania całej paczki przy każdej drobnej aktualizacji:

- **Automatyczna synchronizacja z Wiki (co 30 min)** — GitHub Actions cyklicznie sprawdza `https://xxxots.pl/index.php/wiki`, pobiera aktualny `wiki-data.js` i dzieli go na lekkie moduły Lua w `barbel_mods/barbel_wiki/`. Jeśli na stronie nic się nie zmieniło, nie powstaje żadne puste wydanie.
- **Delta `mods-manifest.json` + SHA-256** — każde wydanie generuje lekki manifest z listą plików (`xxxotsrc.lua` oraz `barbel_mods/**`), ich rozmiarem, sumą kontrolną **SHA-256** oraz bezpośrednim linkiem `raw`. Launcher **[xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)** porównuje sumy lokalne i dociąga wyłącznie różnice (np. 1–2 zmienione pliki wiki zamiast całego folderu).
- **Pełna separacja danych własnych** — folder `barbel_wiki/custom/` (np. baza składników do imbuementów) oraz ręczne pliki (`barbel_wiki.lua`, `loader.lua`, przyszłe moduły) nigdy nie są nadpisywane przez automat wiki.

---

## ✨ Najważniejsze elementy (`v0.0.1`)

### 📚 Biblioteka `BarbelWiki` (Lua)
- **Lazy-loading + pamięć podręczna (`cache`)** — dane nie obciążają startu klienta; każdy moduł lub podgrupa wczytuje się dopiero w momencie pierwszego użycia.
- **27 modułów + podgrupy tematyczne** — gotowe, zindeksowane tabele m.in. dla bossów, potworów, przedmiotów, ekwipunku, poziomów broni, zestawów BiS, Kuźni, Bossiero, Hunting Tasków, NPC, questów i komend.
- **Auto-Discovery nowych sekcji** — gdy administracja doda na wiki zupełnie nową kategorię, skrypt automatycznie wygeneruje dla niej moduł `auto-<nazwa>.lua` i udostępni go w `BarbelWiki` bez ręcznej edycji kodu.

### 🧪 Stała baza `Astral Sources` (`custom/astral-sources-info.lua`)
- Wbudowana lista **72 składników do imbuementów** (*creature products*) z przypisanymi poziomami (`Basic`, `Intricate`, `Powerful`).
- Podpięta bezpośrednio w `barbel_wiki.lua` pod szybki indeks po nazwie (`BarbelWiki.getAstralSource("Orc Tooth")`), w pełni odporna na czyszczenie podczas synchronizacji wiki.

### 🧩 Modularny punkt startowy
- **`xxxotsrc.lua`** → **`barbel_mods/loader.lua`** — czysty punkt wejścia uruchamiany przez OTClient, przygotowany pod kolejne moduły (`barbel_mods/`), w pełni kompatybilny z trybem **Normalny (LPM)** vs **Czysty Klient (PPM)** w launcherze.

---

## 📥 Instalacja i aktualizacje

### 🚀 Zalecana — przez [xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial) *(Delta Updates)*
1. Pobierz i uruchom **[xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)**.
2. Launcher automatycznie sprawdza najnowszy `mods-manifest.json` z zakładki **Releases** tego repozytorium i pobiera wyłącznie nowe lub zmodyfikowane pliki do folderu `mods/`.
3. Wszystkie pliki z `barbel_mods/` i `xxxotsrc.lua` są chronione przez reguły ochrony launchera.

### 🛠️ Ręczna
1. Pobierz pliki z najnowszego wydania (**[Releases](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)**) lub sklonuj repozytorium.
2. Skopiuj plik `xxxotsrc.lua` oraz cały folder `barbel_mods/` bezpośrednio do katalogu `mods/` w swoim kliencie OTClient.
3. Uruchom klienta — `xxxotsrc.lua` automatycznie załaduje `barbel_mods/loader.lua` i `BarbelWiki`.

---

## 📂 Struktura projektu

```text
mods/
├── xxxotsrc.lua                           # Punkt startowy ładowany przez OTClient
├── barbel_mods/
│   ├── loader.lua                         # Główny loader modułów BarbelMods
│   └── barbel_wiki/
│       ├── barbel_wiki.otmod              # Definicja modułu OTClient
│       ├── barbel_wiki.lua                # API, lazy-loading, cache i helpery Lua
│       ├── manifest.lua                   # Auto-generowany rejestr modułów, aliasów i grup
│       ├── modules/                       # Auto-generowane moduły danych z wiki-data.js
│       ├── groups/                        # Podgrupy (bosses, monsters, equipment, weapons, npcs)
│       └── custom/
│           └── astral-sources-info.lua    # Stała baza 72 składników do imbuementów
├── changelogs/                            # Pliki changelog-vX.Y.Z.md wyzwalające Release
├── README.md                              # Dokumentacja projektu
└── LICENSE.md                             # Licencja
```

---

## 🧩 Szybki start z API `BarbelWiki`

Po załadowaniu modułu globalny obiekt `BarbelWiki` jest dostępny w każdym skrypcie Lua oraz w konsoli klienta (`Ctrl+T`):

```lua
-- Potwory i bossy (wielkość liter nie ma znaczenia)
local mob = BarbelWiki.getMonster("Demon")
local bestElem, resist = BarbelWiki.getBestElement("Demon")
local immune = BarbelWiki.isImmuneTo("Demon", "fire")

-- Przedmioty, EQ, BiS, Kuźnia, Bossiero
local item, itemId = BarbelWiki.getItem("Orc Tooth")
local eq = BarbelWiki.getEquipment(itemId)
local bis = BarbelWiki.getBisSet("knight")
local spot = BarbelWiki.getKuzniaSpot("nazwa expowiska")
local pool = BarbelWiki.getBossieroPoolByBoss("nazwa bossa")

-- Składniki do imbuementów (custom/astral-sources-info.lua)
local astral = BarbelWiki.getAstralSource("Orc Tooth")
local allAstral = BarbelWiki.astral_sources

-- Bezpośredni lazy-load dowolnego modułu lub podgrupy
local bosses = BarbelWiki.bosses
local customMobs = BarbelWiki.getGroup("monsters", "custom")
```

<details>
<summary><strong>📖 Pełna lista dostępnych helperów w <code>barbel_wiki.lua</code></strong></summary>

<br>

| Funkcja | Opis |
| :--- | :--- |
| `BarbelWiki.get(name)` / `BarbelWiki.<alias>` | Lazy-load dowolnego modułu z `manifest.lua` lub `custom/` |
| `BarbelWiki.getGroup(group, subName)` | Lazy-load wybranej podgrupy (np. `("monsters", "custom")`) |
| `BarbelWiki.getMonster(name)` / `getBoss(name)` | Dane potwora lub bossa (case-insensitive) |
| `BarbelWiki.getBestElement(name)` / `isImmuneTo(name, elem)` | Najlepszy żywioł oraz sprawdzenie odporności (`>= 100%`) |
| `BarbelWiki.getItem(idOrName)` / `getEquipment(idOrName)` | Wyszukiwanie przedmiotu lub ekwipunku po ID albo nazwie |
| `BarbelWiki.getCustomItem(idOrName)` / `getWeaponLevel(id)` | Customowe przedmioty oraz poziomy broni |
| `BarbelWiki.getBisSet(vocKey)` | Zestaw BiS dla wybranej profesji |
| `BarbelWiki.getBossieroPoolByBoss(bossName)` | Pula Bossiero przypisana do konkretnego bossa |
| `BarbelWiki.getHuntingTask(monsterName)` | Wpisy Hunting Task dla danego potwora |
| `BarbelWiki.getKuzniaSpot(spotName)` | Dane expowiska z systemu Kuźni |
| `BarbelWiki.getNpc(name)` / `getQuest(name)` / `getCommand(cmd)` | Informacje o NPC, questach i komendach serwera |
| `BarbelWiki.getAstralSource(name)` / `getAstralSources()` | Składniki do imbuementów z `custom/astral-sources-info.lua` |

</details>

---

## 🤖 Automatyzacja i wersjonowanie (`vX.Y.Z`)

Projekt korzysta z semantycznego wersjonowania **`vX.Y.Z`** (format wydań: **`xxxOTS-Client-unofficial-vX.Y.Z`**):

| Zmiana | Podbicie wersji | Mechanizm GitHub Actions |
| :--- | :---: | :--- |
| Aktualizacja danych z Wiki | `Z+1` *(patch)* | Automat **`Auto-Sync Wiki`** (co 30 min, tylko przy wykryciu zmian) |
| Nowe mody / funkcje | `Y+1` *(minor)* | Dodanie `changelogs/changelog-vX.Y.Z.md` na `main` lub ręczny workflow |
| Duże zmiany architektury / klienta | `X+1` *(major)* | Dodanie `changelogs/changelog-vX.Y.Z.md` na `main` lub ręczny workflow |

---

## 📚 Powiązane projekty i dokumentacja

| Zasób | Opis |
| :--- | :--- |
| 🚀 **[`xxxOTS-Launcher-unofficial`](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)** | Nieoficjalny launcher (macOS & Windows) z obsługą aktualizacji delta |
| 📦 **[GitHub Releases](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)** | Najnowsze wydanie oraz plik `mods-manifest.json` |
| 📄 **[`LICENSE.md`](LICENSE.md)** | Warunki licencji projektu |
