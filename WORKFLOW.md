# K-Hub

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/kondzio-p/k-hub/main/loader.lua"))()
```

Ta jedna linijka działa w każdej grze. Loader sam wybiera automatyzację po grze. W grze, której hub jeszcze nie zna, otwiera się
samo okno z przyciskiem do skanu. Teraz znamy: **Build an AI**.

# Nowa gra: kto co robi

Instrukcja dla dwóch osób: **Ty** grasz i podajesz pliki, **Claude** czyta kod gry, pisze automatyzację i ją wrzuca.

## Start: wklej to w nowej rozmowie

```
Robimy automatyzację do nowej gry w K-Hub.
Przeczytaj https://github.com/kondzio-p/k-hub/blob/main/WORKFLOW.md i pracuj według niego.

Gra: (nazwa i link)
Gram na: BlueStacks + Delta
Etap, na którym jestem: (początek / środek / koniec, ile mam kasy)
Co robię w kółko ręcznie: (np. zbieram, sprzedaję, kupuję ulepszenie)
Co ma się robić samo: (najważniejsze pierwsze)
Czego hub ma nie ruszać: (np. rzadkie przedmioty, waluta premium)
```

## Czy da się dla każdej gry?

Dla większości, ale nie dla każdej i nie w całości.

| Typ gry | Co da się zrobić |
|---|---|
| Tycoon, symulator, farma, budowanie | Prawie wszystko |
| RPG, questy, zbieranie | Większość, z poprawkami po testach |
| Gry oparte na refleksie lub walce z graczami | Najwyżej statystyki i codzienne rzeczy. Nie robimy przewagi nad innymi graczami |
| Gra z mocnym anty-cheatem | Może się nie udać. Zabezpieczeń nie obchodzimy |

**Ryzyko:** takie skrypty łamią regulamin Robloxa i za każde użycie, także samego skanera, można dostać bana. Nową grę testuj
na koncie, którego Ci nie szkoda.

---

## Część 1: co robisz Ty

### Krok 1. Skan gry

1. W BlueStacks włącz **Ustawienia → Zaawansowane → Android Debug Bridge (ADB)**. Zdalny dostęp zostaw wyłączony.
2. Wejdź do gry **bez innych skryptów** i stań tam, gdzie zwykle grasz (Twoja działka, baza, farma).
3. Otwórz po kolei okna, których używasz: sklep, ulepszenia, questy. Wiele gier wczytuje je dopiero wtedy.
4. Uruchom K-Hub i kliknij **Settings → Another game → Scan** albo wklej w Delcie:
   ```lua
   loadstring(game:HttpGet("https://raw.githubusercontent.com/kondzio-p/k-hub/main/scan.lua"))()
   ```
5. Poczekaj na powiadomienie **DONE** (najwyżej ok. 20 minut) i napisz „gotowe”.

Skaner tylko czyta i zapisuje pliki w emulatorze. Niczego nie wysyła, a nicki i ID graczy usuwa. Czat pomija.

### Krok 2. Jedna runda ręcznie

Najlepszy sposób, żeby pokazać, co się w grze zmienia:

1. Zrób ręcznie **jedną** pełną rundę, np. zbierz → sprzedaj → kup ulepszenie.
2. Wklej skaner jeszcze raz. Zapisze tylko nowy stan, więc potrwa to krótko.
3. Napisz po kolei, co było robione i co się zmieniło, np. „kupione ulepszenie za 500, kasa spadła z 1200 na 700”.

Przyda się też jeden zrzut ekranu z każdego ważnego okna albo krótkie nagranie rundy.

### Krok 3. Testy

Po każdej nowej wersji:

1. Wejdź do gry od nowa i wklej loadstring z góry tej strony.
2. Włącz **tylko** to, o co proszę, i popatrz przez 2–3 minuty.
3. Zostaw na ok. 10–15 minut, potem napisz „gotowe”.
4. Coś nie działa? Napisz, **co miało się stać, a co się stało**, i dołącz zrzut zakładki **Status**. Gdy hub nie startuje, wyślij czerwony tekst z konsoli (F9 albo `/console` na czacie gry).

Na koniec pracy wyłącz ADB.

### Czego nie podawać

Hasła, ciasteczka `.ROBLOSECURITY`, kluczy do innych hubów. Do niczego nie są potrzebne. Nie uruchamiaj też „dumperów” z internetu,
bo często kradną konta.

---

## Część 2: co robi Claude

### Zasady

- Zapis **tylko** do `kondzio-p/k-hub`, nigdy do repo innych autorów.
- Robuxów nie wydajemy. Każdy zakup w grze ma ustawialną rezerwę gotówki.
- Rzeczy nieodwracalnych (sprzedaż rzadkich przedmiotów, rebirth, reset) hub nie robi, dopóki użytkownik ich nie włączy.
- Tylko automatyzacja własnej gry: żadnych aimbotów, szkodzenia innym graczom ani obchodzenia anty-cheatu.
- Skany, raporty i kod gry zostają na dysku w `local/`. Nie trafiają do repo. Przed każdym commitem sprawdź, czy nie ma w nim danych osobowych.
- Pisz wprost, co jest z kodu gry, co jest założeniem, a co widzieliśmy na żywo.
- Odpowiadaj po polsku i krótko. Jedna prośba do użytkownika naraz.

### Etap 1. Pobranie danych

Pliki leżą w emulatorze w `/sdcard/Delta/Workspace/KHub_scan/<id gry>/`. Pobieraj tylko ten folder. Obok leżą cudze pliki
i klucze, których nie ruszamy.

```bash
export MSYS_NO_PATHCONV=1
A="/c/Program Files/BlueStacks_nxt/HD-Adb.exe"
"$A" connect 127.0.0.1:5555      # inny port: status.adb_port w C:\ProgramData\BlueStacks_nxt\bluestacks.conf
"$A" -s 127.0.0.1:5555 pull /sdcard/Delta/Workspace/KHub_scan local/
```

| Plik | Co w nim jest |
|---|---|
| `done.txt` | ile skryptów odczytano, a ile się nie udało |
| `state_1.txt`, `state_2.txt` … | wartości gracza, jego działka, przyciski, teksty z ekranu, drzewo mapy |
| `remotes.txt` | RemoteEvent i RemoteFunction |
| `scripts.txt` | ścieżki wszystkich skryptów klienta |
| `code_1.txt` … | kod, najpierw gry, na końcu biblioteki |
| `only_1.txt` … | skrypty dobrane przez `KHUB_ONLY` |

Brakuje skryptu? Poproś o ponowny skan z wybranymi słowami:

```lua
getgenv().KHUB_ONLY = "Shop,Quest"
loadstring(game:HttpGet("https://raw.githubusercontent.com/kondzio-p/k-hub/main/scan.lua"))()
```

Kodu serwera nie widać nigdy. Limity i odmowy serwera poznajemy dopiero w testach. Skaner podmienia nicki na `ME` i `PLAYER`,
więc takie słowo w środku kodu może być śladem po czyimś nicku.

### Etap 2. Mapa gry

Zapisz w `docs/<gra>.md` własnymi słowami, bez wklejania kodu gry:

1. pętla gry: co daje walutę, na co idzie, co odblokowuje kolejny etap
2. skąd czytać stan (atrybuty, `leaderstats`, moduły danych)
3. jaką akcję wywołuje każdy przycisk: remote, argumenty, odległość, odstęp czasu
4. limity i powody odmowy
5. lista założeń do sprawdzenia na żywo

Różnica między `state_1` i `state_2` pokazuje, które wartości naprawdę zmienia jedna runda.
Pokaż użytkownikowi krótką listę: co da się zautomatyzować, w jakiej kolejności i czego się nie da. Zacznij od tego, co daje najwięcej.

### Etap 3. Kod

- `loader.lua` wybiera grę z tabeli `GAMES` po `game.GameId`. Nowa gra: dopisz do niej wiersz i dodaj plik `games/<id>.lua`.
- `hub.lua` to rdzeń i okno, wspólne dla wszystkich gier. Na górze pliku jest spis tego, co daje grze.
- `games/<id>.lua` zaczyna się od `local B = ...` i kończy na `B.game({ id = "...", name = "...", layout = { ... }, tabs = function(hub) ... end })`.
  Identyfikatory ustawień zaczynają się od `<id>.`, np. `mojagra.sell`. Zakładki i kolumny ustawia `layout`, po tytułach sekcji.
  `hub:live(fn)` podaje tekst do paska, który widać przy zamkniętym oknie.
- Build an AI jest wyjątkiem: `games/buildai.lua` to zestaw zmian do cudzej farmy, którą loader pobiera od autora z ustalonego commita
  (jej kodu nie wrzucamy do repo). Zmiany robi się w `tools/patch.py`, a plik powstaje sam. Do budowania potrzebny jest `BasedHub.lua`
  z tego commita, położony w głównym folderze.
- Jeden pracownik na grę: każda część zgłasza zadanie z ważnością, wykonuje się najważniejsze. Zadanie, które się nie udaje, idzie na bok na coraz dłużej.
- Działaj tak, jak gracz: przez akcje samej gry, z odległości i w tempie, na które pozwala.
- Każda gra od początku ma: osobny przełącznik na każdą funkcję, zakładkę **Status** (co robi, na co czeka, co go blokuje) i raport bez danych graczy pod przyciskiem (sam zapisuje się co 2 minuty tylko na czas testów; kod nowej wersji gry hub czyta raz, do `KHub_scan/`).

### Etap 4. Testy przed wysłaniem

```bash
pip install lupa
python tools/patch.py            # tylko dla Build an AI
python tools/test.py .
python tools/preview.py local/shots   # okno jako strony HTML, do obejrzenia przed wysłaniem
```

Do każdej gry dopisz atrapę: stan z prawdziwego skanu i sprawdzenie każdej decyzji, zwłaszcza zakupów i sprzedaży.
Atrapa sprawdza logikę, a nie to, czy gra tak działa. Mów o tym wprost.

### Etap 5. Wydanie i poprawki

1. Commit i push do `main`, potem porównanie pliku pod linkiem raw z lokalnym. Link może pokazywać starą wersję przez ok. 5 minut.
2. Podaj loadstring, **jedną** rzecz do włączenia i to, co powinno być widać.
3. Po „gotowe” pobierz raport, znajdź przyczynę w danych i popraw.
4. Następna funkcja dopiero wtedy, gdy poprzednia zadziałała na żywo.
5. Potwierdzone fakty dopisz do `docs/<gra>.md`, żeby następna rozmowa nie zaczynała od zera.

### Gdy gra się zaktualizuje

Raport i skan podają wersję gry. Jeśli coś przestało działać: nowy skan z `KHUB_ONLY` dla tych skryptów, porównanie ze starym, poprawka, test.

---

## Skrót

| Etap | Ty | Claude |
|---|---|---|
| 1. Start | wklejasz wiadomość startową | sprawdza, czy hub już zna tę grę |
| 2. Skan | skaner, jedna runda ręcznie, drugi skan | pobiera pliki i czyta kod |
| 3. Plan | wybierasz, co jest najważniejsze | pokazuje, co się da, a czego nie |
| 4. Wersja 1 | włączasz jedną funkcję na 10–15 minut | pisze, testuje na atrapie, wrzuca |
| 5. Poprawki | „gotowe” albo zrzut Status | czyta raport i poprawia |
| 6. Dalej | wybierasz następną funkcję | dokłada ją i zapisuje, co potwierdzone |

## Wydajność

Po każdej zmianie w farmie uruchom `python tools/bench.py`: liczy, ile kosztuje jedno spojrzenie na pełną halę (480 node'ów) i pilnuje, żeby zapamiętane dane nie ukryły zmiany. Bez czytania całej działki od nowa, a dłuższa praca w kawałkach (`BA.breath()`).
