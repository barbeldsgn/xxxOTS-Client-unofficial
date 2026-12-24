<div align="center">

# xxxOTS-Client-unofficial — `v0.0.1`

**Nieoficjalny pakiet modów oraz automatycznie synchronizowana biblioteka danych `BarbelWiki` dla klienta XXXOTS**  
OTClient (Lua) &nbsp;·&nbsp; Auto-Sync Wiki &nbsp;·&nbsp; Delta Updates (`SHA-256`)

<br>

[![Wersja](https://img.shields.io/badge/Wersja-v0.0.1-334155?style=for-the-badge&labelColor=0f172a)](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)
[![Changelog](https://img.shields.io/badge/Changelog-v0.0.1-10b981?style=for-the-badge&labelColor=1f2937)](CHANGELOG.md)
[![Launcher](https://img.shields.io/badge/Launcher-xxxOTS--Launcher--unofficial-0284c7?style=for-the-badge&labelColor=0f172a&logo=github&logoColor=white)](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)

<br>

[🔄 Delta Updates](#-delta-updates--auto-sync-wiki) &nbsp;·&nbsp; [✨ Co już działa](#-najważniejsze-elementy-v001) &nbsp;·&nbsp; [🗺️ Roadmapa](#️-roadmapa--planowane-funkcje) &nbsp;·&nbsp; [📥 Instalacja](#-instalacja-i-aktualizacje) &nbsp;·&nbsp; [📚 Dokumentacja](#-powiązane-projekty-i-dokumentacja)

</div>

<!-- WIKI_STATUS:START -->
> 📚 **Ostatnia aktualizacja BarbelWiki:** `2026-12-23` &nbsp;·&nbsp; **Wersja:** `v0.0.1` &nbsp;·&nbsp; **[Changelog](CHANGELOG.md)**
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
> **Powiązany projekt oraz oficjalne repozytoria XXXOTS (Naroxx):**  
> [![xxxOTS-Launcher-unofficial](https://img.shields.io/badge/barbeldsgn-xxxOTS--Launcher--unofficial-0284c7?style=flat-square&logo=github&logoColor=white)](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)
> [![Oficjalne repo XXXOTS Long](https://img.shields.io/badge/Naroxx-XXXOTS%20Long-d97706?style=flat-square&logo=github&logoColor=white)](https://github.com/Naroxx/xxxots)
> [![Oficjalne repo XXXOTS ULTRA](https://img.shields.io/badge/Naroxx-XXXOTS%20ULTRA-16a34a?style=flat-square&logo=github&logoColor=white)](https://github.com/Naroxx/xxxotsultra)

---

## 🔄 Delta Updates & Auto-Sync Wiki

Pakiet zaprojektowano tak, aby klient pobierał **wyłącznie zmienione pliki** — bez ściągania całej paczki przy każdej drobnej aktualizacji danych z wiki.

| Mechanizm | Jak działa |
| :--- | :--- |
| **Auto-Sync Wiki (co 30 min)** | GitHub Actions cyklicznie sprawdza `https://xxxots.pl/index.php/wiki`, pobiera aktualny `wiki-data.js` i dzieli go na lekkie moduły Lua w `barbel_mods/barbel_wiki/`. Brak zmian na wiki = brak pustego wydania. |
| **Delta `mods-manifest.json` + SHA-256** | Każde wydanie generuje manifest z listą plików (`xxxotsrc.lua` oraz `barbel_mods/**`), ich rozmiarem i sumami **SHA-256**. **[xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)** dociąga wyłącznie różnice (np. 1–2 zmienione pliki). |
| **Separacja danych własnych** | Katalog `barbel_wiki/custom/` (m.in. baza składników imbuementów) oraz ręczne moduły (`barbel_wiki.lua`, `loader.lua`) są całkowicie chronione przed nadpisaniem przez automat wiki. |

---

## ✨ Najważniejsze elementy (`v0.0.1`)

### 📚 Biblioteka `BarbelWiki` (Lua)
- **Lazy-loading + pamięć podręczna (`cache`)** — dane nie spowalniają startu gry; moduły i podgrupy wczytują się dopiero przy pierwszym użyciu.
- **27 modułów + podgrupy tematyczne** — zindeksowane tabele dla bossów, potworów, przedmiotów, ekwipunku, poziomów broni, zestawów BiS, Kuźni, Bossiero, Hunting Tasków, NPC, questów i komend.
- **Auto-Discovery nowych sekcji** — nowe kategorie dodane przez administrację na wiki są automatycznie przekształcane w moduły `auto-<nazwa>.lua` i udostępniane w API `BarbelWiki`.

### 🧪 Stała baza `Astral Sources` (`custom/astral-sources-info.lua`)
- Wbudowana lista **72 składników do imbuementów** (*creature products*) z podziałem na poziomy (`Basic`, `Intricate`, `Powerful`).
- Szybkie wyszukiwanie po nazwie przez `BarbelWiki.getAstralSource("Orc Tooth")`, w pełni odporne na nadpisywanie przy synchronizacji wiki.

### 🧩 Modularny punkt startowy
- **`xxxotsrc.lua` → `barbel_mods/loader.lua`** — czysty loader dla OTClienta przygotowany pod kolejne moduły w `barbel_mods/`, w pełni zgodny z trybem **Normalny (LPM)** i **Czysty Klient (PPM)** w launcherze.

---

## 🗺️ Roadmapa — Planowane funkcje

> [!NOTE]
> Poniższa lista przedstawia planowany kierunek rozwoju pakietu **BarbelMods**. Ma ona charakter orientacyjny — funkcje są wdrażane etapami bez sztywnych terminów, a ich kolejność i zakres mogą ulegać zmianom w trakcie prac.

### 🗺️ Mapa, nawigacja i markery
- **Duża minimapa** — powiększony, czytelniejszy widok mapy podczas eksploracji i polowań.
- **Zestaw markerów Real Tibia + Custom** — przeniesienie gotowych markerów z Real Tibii, oczyszczenie nieaktualnych wpisów pod mapę XXXOTS oraz obsługa własnych markerów zapisywanych globalnie.
- **Odświeżony Marker Editor & *Marker on Tile*** — nowoczesny wygląd edytora, szybkie stawianie markera na konkretnym polu przez **PPM na podłogę** oraz dodawanie markerów ze skrótu klawiszowego (*hotkey*).
- **Pathfinding na minimapie** — wyznaczanie i wizualne zaznaczanie trasy przejścia bezpośrednio na minimapie.

### 📖 Bestiary, Bosstiary i Cyclopedia
- **Nowy tracker Bestiary i Bosstiary** — przebudowany licznik z wyszukiwarką, automatycznym sortowaniem od najwyższego procentu ukończenia oraz ulepszonym widokiem dla bossów.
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
- **Ulepszony czat i Server Log** — konfiguracja *Server Loga*, wydzielenie osobnych zakładek **Loot** i **Server Info** oraz automatyczne otwieranie nowych wiadomości prywatnych w osobnej karcie.
- **Lepsze zarządzanie grupami VIP** — możliwość zmiany nazwy (*rename*) i usuwania grup VIP.
- **Dynamiczny tytuł okna i czystość pod Long** — tytuł okna klienta z profesją i poziomem postaci (widoczny również w `Ctrl+Tab`) oraz automatyczne ukrywanie nieużywanych ikon PvP na serwerze **XXXOTS Long**.

### ⚙️ QoL i poprawki
- **Globalna lootlista** — współdzielenie jednej listy filtrów lootu między wszystkimi kontami i postaciami.
- **Zbieraczka (*Auto-Pickup* z ziemi)** — automatyczne zbieranie przedmiotów z lootlisty leżących na ziemi w zasięgu wzroku (z wykorzystaniem *Browse Field*).
- **Szybki *Inspect* (`LPM + PPM`)** — błyskawiczny podgląd przedmiotów i obiektów kombinacją obu przycisków myszy.
- **Daily Reward Auto-Close** — automatyczne zamykanie okna nagrody dziennej (wyłącznie dla *Reward Shrine*).
- **Domyślne ustawienia analyzerów** — wyłączone wykresy i domyślnie włączony *Raw EXP* w oknach *Skills / Loot / XP Analyzer*.
- **Naprawa zapamiętywania plecaków i Store Inboxa** — stabilne przywracanie otwartych kontenerów i zakładek po relogu.
- **Poprawki wizualne i HUD** — naprawa przezroczystości (*transparencji*), blokada zasłaniania okienek przez czat, poprawki tooltipów (ujemne wartości, ukrywanie) oraz blokada wyskakujących tooltipów na ikonach statusu HUD przy paskach (np. *Haste*).
- **Automatyczna wersja pakietu w grze** — dynamiczne wyświetlanie aktualnego numeru wersji nakładki zsynchronizowanego z wydaniami na GitHubie.

### 🤖 Ulepszenia wbudowanego `XXXBot`
- **Targeting i wybór celu** — ulepszona obsługa run AoE, *Diamond Arrows* i progu HP dla Knighta, tryby zaznaczania (`LHP`, `HHP`, `Closest`), priorytet i podświetlanie **Fiendów**, listy potworów ignorowanych i priorytetowych, dodawanie potworów pomocniczych pod bossy (np. *Drume*) oraz rozdzielenie zakładki ataku na **Bossy** i **Potwory** (z opcją trybu połączonego).
- **Czary, runy i combo** — połączenie run i czarów w jedną kolejkę z priorytetem cooldownów od pierwszego wpisu, *Auto-Aim* dla czarów, kategorie i wyszukiwarka czarów z zachowaniem przeciągania (*drag & drop*), naprawiona weryfikacja zasięgu (stały dystans *Single Target*, limitowany zasięg *AoE*) oraz gotowe combo dla **EK** i **RP**.
- **Zunifikowane leczenie i wsparcie** — jeden inteligentny moduł potionów (3 sloty, automatyczne rozpoznawanie HP% vs Mana% na podstawie typu mikstury, priorytety, suwaki, strzałki, ręczne wpisywanie i ukrywanie zbędnych opcji u profesji magicznych), przebudowana lista *Heal Sio*, lepsze warunki dla *Utamo Vita* / *Cancel Utamo Vita* oraz wsparcie dla *Utura* / *Utura Gran*.
- **Pierścienie, amulety i zestawy EQ** — tryb **„Zawsze w walce”** (poza PZ / przy potworach) dla amuletów i ringów z powrotem do domyślnego po wyczerpaniu (np. *Green Plasma*) oraz nadrzędnymi warunkami ratunkowymi (np. *Might Ring < 20% HP*); menedżer zestawów EQ z nazywaniem, ikonkami, przyciskiem **„Zapisz założony”** oraz opcją **„Zostaw puste”** do zdejmowania przedmiotów z imbuementami.
- **Komfort działania** — rozszerzony *Auto-Food* (wszystko + lista ulubionych) oraz poprawka *Auto-Mount* zapewniająca natychmiastowe włączanie wierzchowca po wyjściu z PZ.

---

## 📥 Instalacja i aktualizacje

### 🚀 Zalecana — przez [xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial) *(Delta Updates)*
1. Pobierz i uruchom **[xxxOTS-Launcher-unofficial](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)**.
2. W zakładce **Ustawienia → Aktualizacje** upewnij się, że przełącznik **BarbelMods** jest włączony dla wybranego serwera.
3. Launcher sam sprawdza `mods-manifest.json`, pobiera wyłącznie zmienione pliki do folderu `mods/` i chroni je przed nadpisaniem podczas aktualizacji bazowego klienta.

<details>
<summary><strong>🛠️ Instalacja ręczna (bez launchera)</strong></summary>

<br>

1. Pobierz pliki z najnowszego wydania (**[Releases](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)**) lub sklonuj repozytorium.
2. Skopiuj plik `xxxotsrc.lua` oraz cały katalog `barbel_mods/` bezpośrednio do folderu `mods/` w swoim kliencie OTClient.
3. Uruchom klienta — `xxxotsrc.lua` automatycznie załaduje `barbel_mods/loader.lua` i `BarbelWiki`.

</details>

---

## 📚 Powiązane projekty i dokumentacja

| Zasób | Opis |
| :--- | :--- |
| 📋 **[`CHANGELOG.md`](CHANGELOG.md)** | Pełna historia zmian (aktualna wersja: **`v0.0.1`**) |
| 🚀 **[`xxxOTS-Launcher-unofficial`](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)** | Nieoficjalny launcher (macOS & Windows) z obsługą aktualizacji delta |
| 📄 **[`LICENSE.md`](LICENSE.md)** | Warunki licencji projektu |
