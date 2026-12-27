# 📋 Changelog — xxxOTS-Client-unofficial

<!-- WIKI_STATUS:START -->
> 📚 **Ostatnia aktualizacja BarbelWiki:** `2026-12-21`
<!-- WIKI_STATUS:END -->

---

## `v0.3.1` [2026-12-28]

**Podsumowanie loota z potwora oraz poprawki Stasha i tooltipów HUD**

### ✨ Nowości
* **`barbel_chat`:** dodano podsumowanie wartości loota z potwora wraz z konfiguracją w oknie `Options`.

### 🐛 Naprawiono
* **`barbel_stash`:** poprawiono segregowanie/sortowanie przedmiotów o wartości `0 gp`.
* **`barbel_qol`:** poprawiono ukrywanie tooltipa na ikonach HUD wyświetlanych na ekranie.

---

## `v0.3.0` [2026-12-28]

**Rozszerzenia czatu, globalna lootlista QuickLoot, globalny guard pól tekstowych oraz duży pakiet nowości QoL i Options**

### ✨ Nowości

* **💬 `barbel_chat` (rozszerzenia czatu):**
  * Automatyczne otwieranie nowych wiadomości prywatnych (**PM**) w osobnej zakładce.
  * Obsługa **Read-Only Tab** oraz wydzielone zakładki **Event Log**, **Server Log** i **Loot Log** z konfiguracją w oknie `Options`.
* **🎒 `barbel_quickloot` (globalna lootlista):**
  * Współdzielenie jednej listy filtrów QuickLoot (*Skipped / Accepted*) między wszystkimi kontami i postaciami.
* **⌨️ `barbel_input` (guard pól tekstowych i menedżer `Esc`):**
  * Globalna ochrona pól tekstowych blokująca przypadkowe chodzenie (`WASD` / strzałki) i wyzwalanie hotkeyów podczas pisania w dowolnym oknie klienta.
  * Centralny menedżer zamykania okien klawiszem `Esc`.
* **⚙️ Rozbudowa `barbel_qol`:**
  * Nowe okno **Move Stackable Item** z polem szybkiego wpisywania ilości (wzór ze *Stash Withdraw*).
  * Przywrócenie opisów ulepszonych czarów w **Wheel of Destiny** (`wheel_spell_desc_fix`).
  * Opcje ukrycia paska statusów oraz pasków HP/Many przy panelu ekwipunku (`inventory_bars_options`).
  * Poprawka przesuniętych ikon imbuingu w oknie **Imbuing Shrine** (`imbuing_icons_fix`).
  * Domyślne ustawienia analyserów (*Skills / Loot / XP*): wyłączone wykresy (*Graph / Gauge*) oraz domyślnie włączony **Raw XP** (`analyser_defaults`).
* **🛠️ Rozbudowa `barbel_options` i `barbel_lib`:**
  * Nowa karta **Special Conditions** w `Interface -> HUD` (integracja z `ConditionsHUD`).
  * Nowy komponent wyboru koloru (`color_picker`), rozbudowa `screenshot_manager`, `actionbars_section`, `draft_manager`, `registry` oraz spójności UI.
  * Wspólny resolver cen przedmiotów (`item_price_resolver.lua` z cache O(1): Cyclopedia Custom, Market, NPC Lolek / God Narox).

### 🔧 Zmieniono i poprawiono

* **`barbel_stash` i `barbel_minimap`:** poprawki w `withdraw_modal`, `badges`, `container_badges` i `minimap_interactions` oraz integracja z `barbel_input` i `barbel_options`.
* **`barbel_qol` i `barbel_lib`:** dopracowanie `pvp_hide_long`, `tooltip_fix` oraz `tracker_helper`.
* **`loader.lua` i `barbel_lib`:** dodano `barbel_input`, `barbel_chat` i `barbel_quickloot` do kolejności ładowania i `BarbelLib.reloadAll()`.

---

## `v0.2.0` [2026-12-27]

**Przebudowane okna Options i Supply Stash oraz poprawki QoL**

### ✨ Nowości

* **⚙️ `barbel_options` (przebudowane okno Options):**
  * Nowoczesny, spójny interfejs (100% EN) oparty na kartach, lewym panelu kategorii (`Misc.` przypięte u dołu) oraz publicznym rejestrze `_G.BarbelOptions` dla pozostałych modułów.
  * Transakcyjny tryb roboczy (*Draft Manager*) dla przycisków **Apply / Ok / Cancel**.
  * Ochrona hotkeyów i pasków akcji (*Character Hotkeys Guard*) przed utratą lub rozjechaniem po śmierci, relogu oraz przełączaniu *Chat On/Off*.
  * Obsługa zrzutów ekranu (*Screenshots*): cross-platformowe **Open Folder** (macOS / Windows), weryfikacja PNG i auto-screenshoty.
  * Odświeżona sekcja dźwięku (suwaki 0–100%, podgląd na żywo, poprawka `toggleMute`), sekcja *Action Bars* (w tym poprawka Bar 9 i potwierdzenia) oraz *General Hotkeys* (układ 2 kart + dropdown z akcjami).
* **📦 `barbel_stash` (rozbudowane okno Supply Stash):**
  * Pełny zamiennik `game_stash` z dokowanymi panelami **Categories** (w tym kontekstowy *Equipable Filter*) oraz **Filters** (12 trybów sortowania, filtr handlarza, zapisywanie i czyszczenie filtrów).
  * Dwuuchwytowy, dynamiczny suwak ceny oraz pasek podsumowania z liczbą stacków, wagą oraz wyceną **Market / NPC** zasilaną danymi z `BarbelWiki` (Lolek, God Narox, wagi, Delivery, EQ).
  * System znaczników (*badges*: **Pinned**, **Delivery**, **Imbuement**, **NPC**) zarówno w siatce Stasha, jak i w otwartych kontenerach/plecakach (z pominięciem przedmiotów z Tier > 0).
  * Przebudowany modal wyboru ilości przy wypłacie ze Stasha oraz przypinanie ulubionych przedmiotów per postać (zapis JSON + `.bak`).

### 🔧 Zmieniono i poprawiono

* **`barbel_qol`:**
  * Rozszerzono ukrywanie elementów PvP w panelu ekwipunku na serwerze **XXXOTS Long** (przycisk PvP oraz 4 tryby Expert PvP) wraz z podsuwaniem przycisku *Stop*, aby nie zostawała pusta luka.
  * Poprawiono separator w tytule okna klienta na Windows na czyste ASCII (` - `) dla pełnej zgodności z Win32 `SetWindowTextA`.
* **`loader.lua` i `barbel_lib`:**
  * Zarejestrowano `barbel_options` oraz `barbel_stash` (jako zamiennik `game_stash`) w kolejności ładowania i w `BarbelLib.reloadAll()`.

---

## `v0.1.0` [2026-12-27]

**Pierwszy pełny pakiet modułów gracza: rozsuwana minimapa ze znacznikami, ulepszone Bestiary/Bosstiary oraz poprawki QoL**

### ✨ Nowości

* **🗺️ `barbel_minimap` (rozsuwana minimapa i system znaczników):**
  * Rozsuwana i dokowana minimapa (1–3 kolumny, zmiana wysokości w pionie) z przełącznikiem trybu terenu (dzień/noc), kompasem, piętrami, zoomem oraz otwieraniem pełnej mapy / Cyclopedii.
  * Automatyczne rozpoznawanie i wyświetlanie nazw stref z bazy `barbel_wiki/custom/minimap-areas-info.lua`.
  * Wizualizacja ścieżki auto-walka po kliknięciu na minimapę (powyżej 10 kratek) wraz z pinezką celu.
  * Rozbudowany system **35 ikon znaczników** z personalizacją koloru, ramki i animacji (podgląd na żywo w oknie *Mark Settings*), edytor znaczników (*Create/Edit Mark*), szybkie menu pod PPM (*Quick Menu* z przeciąganiem), stawianie znacznika na konkretnym polu oraz skrót klawiszowy (*hotkey*).
  * Natychmiastowy zapis globalnych ustawień i znaczników w `/barbel_settings/barbel_minimap/` z kopią zapasową `.bak`.
* **📖 `barbel_bestiary` (ulepszony Bestiary Tracker):**
  * Wbudowana wyszukiwarka potworów bezpośrednio w oknie *Bestiary Tracker*, licznik na pasku, klikalne wpisy oraz automatyczne sortowanie.
* **👑 `barbel_bosstiary` (Bosstiary Tracker i Boss Cooldowns):**
  * Wyszukiwarka, licznik na pasku, klikalność i sortowanie w *Bosstiary Tracker*.
  * Ulepszone okno *Boss Cooldowns* z opcją **Show no CD on top**, ukrywaniem wybranych bossów pod PPM oraz przywracaniem wszystkich ukrytych.
  * Klikalna ikona zegara na kartach bossów w oknie Bosstiary do szybkiego zarządzania widocznością.
* **⚙️ `barbel_qol` (poprawki komfortu gry):**
  * Poprawione pozycjonowanie tooltipów wewnątrz okna gry (przerzut i blokada wychodzenia poza krawędź ekranu).
  * Niezawodny *Look / Inspect* pod kombinacją `LPM + PPM` z zatrzaskiem.
  * Automatyczne ukrywanie nieużywanych ikon PvP w panelu ekwipunku na serwerze **XXXOTS Long**.
  * Opcjonalny dynamiczny tytuł okna klienta na Windows.
* **🧩 `barbel_lib` i nowy `loader.lua`:**
  * Wspólna biblioteka pomocnicza (`settings_store` z bezpiecznym zapisem `.bak` do `/barbel_settings/` oraz `tracker_helper` współdzielony między Bestiary i Bosstiary).
  * Bezpieczny loader automatycznie odkrywający moduły `.otmod` z mechanizmem rollbacku (w razie błędu przywraca oryginalny moduł admina).

### 🤖 Automatyzacja i dokumentacja
* Uproszczono system changelogów do pojedynczego pliku `CHANGELOG.md` w katalogu głównym.
* Dodano automatyczną synchronizację badge'y i wersji w `README.md` oraz daty `BarbelWiki` w `CHANGELOG.md` (`.github/scripts/update_client_docs.py`).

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
