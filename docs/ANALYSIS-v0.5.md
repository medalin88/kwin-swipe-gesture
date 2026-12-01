# Analyse von v0.5.0 (`legacy/install-v0.5.0.sh`)

Statische Prüfung des Skripts gegen den KWin-Quellcode (`invent.kde.org/plasma/kwin`,
Stand Commit `63ea98b`, 2026-12-01). Auf echter Hardware wurde nicht getestet – die
Laufzeitbeobachtungen stammen vom Nutzer („funktioniert und sieht gut aus“).

## Kurzantworten

| Frage | Antwort |
|---|---|
| Gibt es `--help`? | **Nein.** Bekannt sind nur `--set KEY WERT` und `--uninstall`; alles andere endet mit „Unbekannte Option“. |
| Ist es reboot-sicher? | **Ja**, mit Einschränkungen (siehe unten). |
| Tut es, was es soll? | Im Kern ja. Es gibt einen echten Konflikt mit der eingebauten Arbeitsflächen-Geste und eine Sicherheitslücke bei Fenstertiteln (F1, F11). |

## Reboot-Sicherheit

Das Skript liegt dauerhaft unter `~/.local/share/kwin/scripts/appkarussell/`. Aktiviert
wird es über `kwinrc` → `[Plugins] appkarussellEnabled=true`, die Einstellungen stehen in
`kwinrc` → `[Script-appkarussell]`. KWin lädt aktivierte Skripte bei jeder Anmeldung
(`Scripting::start`, auch nach `configChanged`). Damit übersteht es Neustart und Abmelden.

Einschränkungen:
- **Nur Wayland.** Unter X11 bekommt KWin keine libinput-Touchpadgesten.
- Wurde mit gesetztem `XDG_DATA_HOME` installiert, das bei der Anmeldung nicht gesetzt ist,
  findet KWin das Skript nicht.
- Die „zuletzt benutzt“-Reihenfolge lebt nur im Speicher. Nach einem Neustart beginnt sie
  mit der Stapelreihenfolge der Fenster. Das ist so gewollt.

## Verifiziert korrekt

| Punkt | Beleg |
|---|---|
| `maxTravel = 200` passt zur KWin-Strecke | `gestures.h`: `s_minimumDelta = 200`; `progress = min(|delta| / 200, 1)` |
| Erkennung des Loslassens (`endEvents` + `Qt.callLater`) ist robust | Beim Richtungswechsel über den Startpunkt laufen `cancelled()` der alten Geste und der Start und `progress` der neuen **synchron** im selben `updateSwipeGesture()`-Aufruf. `movedAfterEnd` ist also gesetzt, bevor `checkEnd` läuft. |
| Echtes Loslassen meldet genau ein Ende | `endSwipeGesture()`: je aktiver Geste `triggered()` (Strecke ≥ 200) oder `cancelled()` |
| `Workspace.isEffectActive("overview")` existiert | `workspace_wrapper.h:528` |
| `KWin.readConfig` liest `[Script-<id>]` | `scripting.cpp:121` |
| Auswahl und Ziel stimmen überein | `detent()` ist streng monoton und lässt ganze und halbe Zahlen unverändert, daher gilt `round(detent(p)) == round(p)` |
| Auf dem Sperrbildschirm wird nichts ausgelöst | `LockScreenFilter` fängt Swipe-Events vor dem `GlobalShortcutFilter` ab (`input.cpp`) |
| Shell-Teil | `bash -n` ist sauber, Heredocs sind gequotet (`<<'EOF'`), keine Netzwerkzugriffe |

## Befunde

Schweregrad: **hoch** = falsches Verhalten im Alltag, **mittel** = stört oder ist
riskant, **niedrig** = Schönheitsfehler.

| ID | Schwere | Befund | Empfehlung für v1 |
|---|---|---|---|
| F1 | hoch | **Gestenkonflikt:** KWin registriert selbst 3- und 4-Finger links/rechts für den Arbeitsflächenwechsel (`virtualdesktops.cpp:811-814`). Alle Gesten mit gleicher Fingerzahl und Richtung laufen **gleichzeitig** (`GestureRecognizer::startSwipeGesture`). Mit mehr als einer Arbeitsfläche nebeneinander wechselt KWin die Fläche, und das Karussell bricht über `onCurrentDesktopChanged` ab. Mit nur einer Spalte tut die eingebaute Geste nichts. Das erklärt vermutlich, warum es beim Nutzer funktioniert. Für die 4-Finger-Aktivitätengeste gilt dasselbe. | `doctor` prüft das Arbeitsflächenraster (`kwinrc [Desktops] Number/Rows`) und warnt. In der TUI erscheint der Hinweis bei jeder betroffenen Geste. Eine Einstellung zum Abschalten der eingebauten Geste ist in KWin nicht bekannt, das ist zu verifizieren. |
| F2 | mittel | **Updates greifen erst nach dem Neuanmelden.** Alle Skripte teilen sich eine `QQmlEngine` (`scripting.cpp`), die kompilierte Komponenten nach URL zwischenspeichert. Der Pfad ist fest `contents/ui/main.qml` (`scripting.cpp:723`). | `main.qml` als dünner Lader: `Loader { source: "build-" + KWin.readConfig("BuildId") + "/Main.qml" }`. Der Installer schreibt jeden Build in ein neues Verzeichnis und setzt `BuildId`. Eine neue URL umgeht den Cache. Gilt ab v1 und muss auf echter Hardware verifiziert werden. |
| F3 | mittel | Kein `--help`, keine Beschreibung der Einstellungen | Hilfe kommt aus dem Einstellungsregister, siehe `CLI-TUI.md` |
| F4 | mittel | Keine Prüfung der Umgebung: `busctl`, `kwriteconfig6`, Plasma 6, Wayland, laufendes KWin. Fehlt `kwriteconfig6`, bricht das Skript wegen `set -e` mit einer kryptischen Meldung ab. | Funktion `require_environment` mit klaren Meldungen |
| F5 | niedrig | `--uninstall` lässt `[Script-appkarussell]` und den Plugin-Schlüssel in `kwinrc` zurück | `uninstall --purge` löscht beides |
| F6 | niedrig | Der 15-s-Watchdog bricht ab, wenn man die Finger lange am Rand hält | Den Watchdog nur ohne Ereignisse laufen lassen: `edgeTimer` nicht als Aktivität werten, ihn aber bei jedem Fortschritt neu starten |
| F7 | niedrig | `onWindowRemoved` verschiebt die Indizes in `items`, die Auswahl springt | Position um 1 korrigieren, wenn das entfernte Fenster vor der Auswahl lag |
| F8 | mittel | Kein Schutz gegen `sudo`/root: Mit `sudo` landen die Dateien root-eigen im Home oder unter `/root`, und `busctl --user` schlägt fehl | Bei `EUID == 0` abbrechen |
| F9 | niedrig | `--set` prüft weder Schlüssel noch Wert. Ungültige Werte fallen in QML still auf den Standard zurück. | Prüfung über das Einstellungsregister (Typ, Bereich, Auswahl) |
| F10 | niedrig | `metadata.json` nennt als Autor „local“ | „Enkiedu Development“ |
| F11 | mittel | **Fenstertitel als Rich Text:** `Text { text: focused.caption }` hat das voreingestellte `textFormat: Text.AutoText`. Ein Titel mit HTML, etwa ein Webseitentitel im Browser, wird als Rich Text gerendert, `<img src=…>` eingeschlossen. | `textFormat: Text.PlainText` (siehe `SECURITY.md`) |
| F12 | niedrig | Nach einem `--set` wird das Skript neu geladen. Neue Werte greifen, neuer QML-Code nicht (F2). | erledigt sich mit F2 |

## Was v0.5.0 nicht kann

- `--help` und eine Beschreibung der Parameter
- Glow, Größen, Farben und Zeiten einstellen (alles fest im QML)
- Andere Darstellungen (Cover Switch, Flip Switch, große Icons, Vorschaubild-Raster)
- Mehrere oder eigene Gesten, Gesten einzeln an- und ausschalten
- Aktivitäten wechseln
- Eine Bedienoberfläche im Terminal
- Mehrsprachigkeit

## Umsetzung in v1.0.0

| ID | Status |
|---|---|
| F1 | `doctor`, `list`/TUI warnen je Geste. Die eingebaute Geste bleibt aktiv (KWin bietet keinen Schalter, siehe offene Frage 3 in `ROADMAP.md`). |
| F2 | Lader `main.qml` + `build-<BuildId>/`. Gilt ab v1, beim Umstieg von v0.5 einmal neu anmelden (das Skript sagt es). |
| F3 | `--help`, `help KEY`, `help BEFEHL`, `?` in der TUI |
| F4 | Prüfung der Programme, Warnung ohne Wayland, `doctor` |
| F5 | `uninstall --purge` |
| F6 | Zeitlimit einstellbar (`Timeout`, 5–120 s). Es misst die Zeit ohne Ereignisse. |
| F7 | `Controller.removeAt` hält die Auswahl auf demselben Fenster |
| F8 | Abbruch als root |
| F9 | Prüfung über das Register |
| F10 | `Authors: Enkiedu Development` |
| F11 | `Text.PlainText` |
| F12 | erledigt mit F2 |
