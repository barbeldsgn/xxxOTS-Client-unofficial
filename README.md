<div align="center">

# xxxOTS-Client-unofficial — `v0.3.0`

**Nieoficjalny pakiet modów dla klienta XXXOTS**  
OTClient &nbsp;·&nbsp; Automatyczne aktualizacje przez Launcher

<br>

[![Wersja](https://img.shields.io/badge/Wersja-v0.3.0-334155?style=for-the-badge&labelColor=0f172a)](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)
[![Changelog](https://img.shields.io/badge/Changelog-v0.3.0-10b981?style=for-the-badge&labelColor=1f2937)](CHANGELOG.md)

[![Launcher](https://img.shields.io/badge/Launcher-xxxOTS--Launcher--unofficial-0284c7?style=for-the-badge&labelColor=0f172a&logo=github&logoColor=white)](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)

<br>

[✨ Co już działa](#co-dziala) &nbsp;·&nbsp; [🗺️ Roadmapa](#roadmapa) &nbsp;·&nbsp; [📥 Instalacja](#instalacja) &nbsp;·&nbsp; [📚 Dokumentacja](#dokumentacja)

</div>

<!-- WIKI_STATUS:START -->
> 📚 **Ostatnia aktualizacja BarbelWiki:** `2026-12-21` &nbsp;·&nbsp; **Wersja:** `v0.3.0` &nbsp;·&nbsp; **[Changelog](CHANGELOG.md)**
<!-- WIKI_STATUS:END -->

---

> [!WARNING]
> **Ważna informacja / Zastrzeżenie**
>
> To jest **nieoficjalny pakiet modów i danych klienta** dla serwera **XXXOTS**.
> - **Nie jestem twórcą ani członkiem administracji serwera XXXOTS.**
> - **Nie mam żadnego dostępu do plików serwerowych**, silnika serwera, bazy danych ani zaplecza administracyjnego.
> - **Zgodność z serwerem (Long vs ULTRA):** pakiet jest tworzony i testowany pod wersję **XXXOTS Long** — może nie być zgodny z serwerem **XXXOTS ULTRA** (część funkcji może nie działać poprawnie, a niektóre elementy mogą być ukryte).
> - Cały projekt działa wyłącznie **po stronie klienta** (folder `mods/`) i został **zvibecodowany** na podstawie publicznie dostępnych danych z wiki serwera oraz struktury OTClienta.
> - Używasz go na własną odpowiedzialność.
>
> **Oficjalne repozytoria projektu XXXOTS (Naroxx):**  
> [![Oficjalne repo XXXOTS Long](https://img.shields.io/badge/Naroxx-XXXOTS%20Long-d97706?style=flat-square&logo=github&logoColor=white)](https://github.com/Naroxx/xxxots)
> [![Oficjalne repo XXXOTS ULTRA](https://img.shields.io/badge/Naroxx-XXXOTS%20ULTRA-16a34a?style=flat-square&logo=github&logoColor=white)](https://github.com/Naroxx/xxxotsultra)

---

<a id="co-dziala"></a>
## ✨ Co już działa

- **💬 Rozszerzony czat (`barbel_chat`)** — automatyczne otwieranie wiadomości prywatnych (PM) w nowej zakładce, *Read-Only Tab* oraz wydzielone zakładki **Event Log**, **Server Log** i **Loot Log** z konfiguracją w `Options`.
- **🎒 Globalna lootlista (`barbel_quickloot`)** — jedna lista filtrów QuickLoot (*Skipped / Accepted*) współdzielona między wszystkimi kontami i postaciami.
- **⌨️ Globalny guard pól tekstowych (`barbel_input`)** — blokada przypadkowego chodzenia (`WASD` / strzałki) i odpalania hotkeyów podczas pisania w dowolnym polu tekstowym oraz spójna obsługa klawisza `Esc`.
- **⚙️ Przebudowane okno Options (`barbel_options`)** — czytelny interfejs w kartach (100% EN) z transakcyjnym **Apply / Ok / Cancel**, ochroną hotkeyów i actionbarów, kartą *Special Conditions* w HUD, cross-platformowym *Open Folder* dla screenshotów (macOS/Windows), suwakami dźwięku 0–100% z podglądem na żywo oraz odświeżonymi sekcjami *Action Bars* i *General Hotkeys*.
- **📦 Rozbudowane okno Supply Stash (`barbel_stash`)** — dokowane panele *Categories* i *Filters* (12 trybów sortowania, dwuuchwytowy suwak ceny), wycena Market/NPC i wagi z `BarbelWiki`, znaczniki (*Pinned*, *Delivery*, *Imbuement*, *NPC*) w Stashu i plecakach oraz szybki modal wypłaty.
- **🗺️ Rozsuwana minimapa i system 35 znaczników (`barbel_minimap`)** — powiększana, dokowana minimapa z nazwami stref, ścieżką auto-walka i pinezką celu, 35 ikonami znaczników (kolory, ramki, animacje, podgląd na żywo), szybkim menu PPM, stawianiem znacznika na polu oraz globalnym zapisem.
- **📖 Ulepszony Bestiary Tracker (`barbel_bestiary`)** — wbudowana wyszukiwarka, licznik na pasku, klikalne wpisy oraz automatyczne sortowanie.
- **👑 Bosstiary Tracker i Boss Cooldowns (`barbel_bosstiary`)** — wyszukiwarka i sortowanie w trackerze, opcja **Show no CD on top**, ukrywanie bossów pod PPM, przywracanie ukrytych oraz klikalna ikona zegara na kartach w oknie Bosstiary.
- **🛠️ Poprawki QoL (`barbel_qol`)** — okno *Move Stackable Item* z polem ilości, przywrócone opisy czarów w *Wheel of Destiny*, opcje ukrycia paska statusów i HP/Many przy ekwipunku, poprawka ikon w *Imbuing Shrine*, domyślny *Raw XP* bez wykresów w analyserach, *Look / Inspect* pod `LPM + PPM`, poprawione tooltipy, ukrywanie ikon PvP na **XXXOTS Long** oraz opcjonalny tytuł okna na Windows.
- **📚 Zawsze aktualna baza `BarbelWiki`** — wbudowane dane z wiki serwera (bossy, potwory, ekwipunek, zestawy BiS, Kuźnia, Bossiero, Hunting Taski, NPC, questy, komendy oraz 72 składniki do Imbuementów), które automatycznie aktualizują się wraz ze zmianami na serwerze i wczytują się na żądanie (*lazy-loading*).
- **⚡ Szybkie aktualizacje i bezpieczna instalacja** — przez **[xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)** pakiet sam pobiera wyłącznie zmienione pliki i jest w pełni zgodny z uruchamianiem **z modami (LPM)** oraz jako **Czysty Klient (PPM)**.

---

<a id="roadmapa"></a>
## 🗺️ Roadmapa — Planowane funkcje

> [!NOTE]
> Poniższa lista przedstawia planowany kierunek rozwoju pakietu **BarbelMods**. Ma ona charakter orientacyjny — funkcje są wdrażane etapami bez sztywnych terminów, a ich kolejność i zakres mogą ulegać zmianom w trakcie prac.

### 🗺️ Mapa, nawigacja i markery
- **Uzupełnienie customowych markerów XXXOTS** — zestaw markerów z Real Tibii jest już gotowy; pozostało uzupełnienie brakujących markerów dla części stref customowych serwera.

### 📖 Bestiary, Bosstiary i Cyclopedia
- **Opcjonalny Auto-Tracker Bestiary** — automatyczne śledzenie bitych potworów z możliwością włączenia/wyłączenia w opcjach.
- **Poprawki Cyclopedii i charmów** — naprawa błędów Cyclopedii z Bestiary, poprawione popupy z cenami charmów, wyświetlanie *Charm Points* w pozostałych zakładkach oraz uproszczone, szybsze podpinanie charmów dopasowane do ich globalnego działania na serwerze.
- **Auto-żywioł na bossy** — automatyczne podpowiadanie najlepszego żywiołu dla danego bossa.

### 🏪 Market i NPC
- **Pełny redesign Marketu** — odświeżony interfejs, automatyczne odświeżanie ofert oraz suwak/pasek do szybkiego wyboru ilości kupowanych przedmiotów.
- **Nowe okno dialogowe NPC** — przeprojektowane okno rozmowy z NPC z opcją przełączenia z powrotem na klasyczne w ustawieniach.

### 🪨 Kamienie i Historia Bossów
- **Ulepszony system kamieni** — lepsza minimapa kamieni, sprawniejsze odświeżanie oraz powiadomienia o aktywnych kamieniach.
- **Historia kamieni i bossów** — dziennik pokonanych kamieni i bossów z podziałem na konkretne bossy oraz zintegrowanym licznikiem lootu.

### 🎨 Interfejs (UI i panele)
- **Logowanie na wiele kont (*Multi-Account*)** — wygodna lista kont w stylu RubinOT umożliwiająca błyskawiczne przełączanie postaci i kont.
- **Globalny zapis układu i rozmiaru paneli** — nowa zakładka w ustawieniach pozwalająca włączyć lub wyłączyć globalne zapamiętywanie pozycji i wielkości okien między postaciami.
- **Tryb *Don't stretch window*** — zapisywanie aktualnej pozycji okna i blokada przypadkowego rozsuwania czatu.
- **Lepsze zarządzanie grupami VIP** — możliwość zmiany nazwy (*rename*) i usuwania grup VIP.

### ⚙️ QoL i poprawki
- **Zbieraczka (*Auto-Pickup* z ziemi)** — automatyczne zbieranie przedmiotów z lootlisty leżących na ziemi w zasięgu wzroku (z wykorzystaniem *Browse Field*).
- **Daily Reward Auto-Close** — automatyczne zamykanie okna nagrody dziennej (wyłącznie dla *Reward Shrine*).
- **Naprawa zapamiętywania plecaków i Store Inboxa** — stabilne przywracanie otwartych kontenerów i zakładek po relogu.
- **Poprawki wizualne i HUD** — naprawa przezroczystości (*transparencji*), blokada zasłaniania okienek przez czat oraz blokada wyskakujących tooltipów na ikonach statusu HUD przy paskach (np. *Haste*).

### 🤖 Ulepszenia wbudowanego `XXXBot`
- **Targeting i wybór celu** — ulepszona obsługa run AoE, *Diamond Arrows* i progu HP dla Knighta, tryby zaznaczania (`LHP`, `HHP`, `Closest`), priorytet i podświetlanie **Fiendów**, listy potworów ignorowanych i priorytetowych, dodawanie potworów pomocniczych pod bossy (np. *Drume*) oraz rozdzielenie zakładki ataku na **Bossy** i **Potwory** (z opcją trybu połączonego).
- **Czary, runy i combo** — połączenie run i czarów w jedną kolejkę z priorytetem cooldownów od pierwszego wpisu, *Auto-Aim* dla czarów, kategorie i wyszukiwarka czarów z zachowaniem przeciągania (*drag & drop*), naprawiona weryfikacja zasięgu (stały dystans *Single Target*, limitowany zasięg *AoE*) oraz gotowe combo dla **EK** i **RP**.
- **Zunifikowane leczenie i wsparcie** — jeden inteligentny moduł potionów (3 sloty, automatyczne rozpoznawanie HP% vs Mana% na podstawie typu mikstury, priorytety, suwaki, strzałki, ręczne wpisywanie i ukrywanie zbędnych opcji u profesji magicznych), przebudowana lista *Heal Sio*, lepsze warunki dla *Utamo Vita* / *Cancel Utamo Vita* oraz wsparcie dla *Utura* / *Utura Gran*.
- **Pierścienie, amulety i zestawy EQ** — tryb **„Zawsze w walce”** (poza PZ / przy potworach) dla amuletów i ringów z powrotem do domyślnego po wyczerpaniu (np. *Green Plasma*) oraz nadrzędnymi warunkami ratunkowymi (np. *Might Ring < 20% HP*); menedżer zestawów EQ z nazywaniem, ikonkami, przyciskiem **„Zapisz założony”** oraz opcją **„Zostaw puste”** do zdejmowania przedmiotów z imbuementami.
- **Komfort działania** — rozszerzony *Auto-Food* (wszystko + lista ulubionych) oraz poprawka *Auto-Mount* zapewniająca natychmiastowe włączanie wierzchowca po wyjściu z PZ.

---

<a id="instalacja"></a>
## 📥 Instalacja i aktualizacje

### 🚀 Zalecana — przez [xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)
1. Pobierz i uruchom **[xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)**.
2. W zakładce **Ustawienia → Aktualizacje** upewnij się, że przełącznik **BarbelMods** jest włączony dla wybranego serwera.
3. Launcher sam pobiera aktualizacje modów i wiki do folderu `mods/` oraz chroni je podczas aktualizacji bazowego klienta gry.

<details>
<summary><strong>🛠️ Instalacja ręczna (bez launchera)</strong></summary>

<br>

1. Pobierz pliki z najnowszego wydania (**[Releases](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)**) lub sklonuj repozytorium.
2. Skopiuj plik `xxxotsrc.lua` oraz cały katalog `barbel_mods/` bezpośrednio do folderu `mods/` w swoim kliencie OTClient.
3. Uruchom klienta — pakiet załaduje się automatycznie przy starcie gry.

</details>

---

<a id="dokumentacja"></a>
## 📚 Powiązane projekty i dokumentacja

| Zasób | Opis |
| :--- | :--- |
| 📋 **[`CHANGELOG.md`](CHANGELOG.md)** | Pełna historia zmian (aktualna wersja: **`v0.3.0`**) |
| 🚀 **[`xxxOTS-Launcher-unofficial`](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)** | Nieoficjalny launcher (macOS & Windows) z automatycznymi aktualizacjami |
| 📄 **[`LICENSE.md`](LICENSE.md)** | Warunki licencji projektu |
