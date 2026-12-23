<div align="center">

# xxxOTS-Client-unofficial — `v0.0.1`

**Nieoficjalny pakiet modów oraz automatycznie synchronizowana biblioteka danych `BarbelWiki` dla klienta XXXOTS**  
OTClient (Lua) &nbsp;·&nbsp; Auto-Sync Wiki (co 30 min) &nbsp;·&nbsp; Delta Updates (`SHA-256`)

<br>

[![Wersja](https://img.shields.io/badge/Wersja-v0.0.1-334155?style=for-the-badge&labelColor=0f172a)](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest)

[![Changelog](https://img.shields.io/badge/Windows%20Changelog-v1.1.0-10b981?style=for-the-badge&labelColor=1f2937)](CHANGELOG-v0.0.1.md)

[![Launcher](https://img.shields.io/badge/Launcher-xxxOTS--Launcher--unofficial-0284c7?style=for-the-badge&labelColor=0f172a&logo=github&logoColor=white)](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)

<br>

[📥 Najnowszy Release](https://github.com/barbeldsgn/xxxOTS-Client-unofficial/releases/latest) &nbsp;·&nbsp; [📋 Pełny Changelog](CHANGELOG-v0.0.1.md) &nbsp;·&nbsp; [🚀 Pobierz Launcher](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial) &nbsp;·&nbsp; [📄 Licencja](LICENSE.md)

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

## 📚 Powiązane projekty i dokumentacja

| Zasób | Opis |
| :--- | :--- |
| 📋 **[`CHANGELOG-v0.0.1.md`](CHANGELOG-v0.0.1.md)** | Pełna lista zmian w wersji **`v0.0.1`** |
| 🚀 **[`xxxOTS-Launcher-unofficial`](https://github.com/barbeldsgn/xxxOTS-Launcher-unofficial)** | Nieoficjalny launcher (macOS & Windows) z obsługą aktualizacji delta |
| 📄 **[`LICENSE.md`](LICENSE.md)** | Warunki licencji projektu |
