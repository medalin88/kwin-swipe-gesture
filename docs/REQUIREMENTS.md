# Anforderungen v1.0

Stand: alle **Muss**-Anforderungen sind in v1.0.0 umgesetzt (Ausnahmen und Nachweise in
`ROADMAP.md`).

Zusammengetragen aus den Wünschen des Auftraggebers (Enkiedu Development, 2026-12-01).
Jede Anforderung hat eine ID, auf die Commits, Tests und der Changelog verweisen.
**Muss** = Teil von v1.0, **Soll** = v1.x, **Kann** = Idee.

## Rahmen

| ID | Prio | Anforderung |
|---|---|---|
| R-01 | Muss | Alles steckt in **einer** Datei `kwin-swipe-gesture.sh`: Installer, CLI, TUI und eingebettetes KWin-Skript (QML). Der Umbau darf vollständig sein. |
| R-02 | Muss | Clean Code: kleine Funktionen mit einer Aufgabe, sprechende Namen, Kapselung in Module (siehe `ARCHITECTURE.md`), keine Duplikate, wenige und präzise Kommentare (das *Warum*, nicht das *Was*). |
| R-03 | Muss | Erweiterbar ohne Umbau: Eine neue Einstellung, Darstellung, Quelle oder Geste bedeutet je einen Eintrag in einem Register plus eine Komponente. |
| R-04 | Muss | Zielsystem: KDE Plasma 6, Wayland, Bash ≥ 5. Abhängigkeiten nur `busctl`, `kwriteconfig6`, `kreadconfig6` und coreutils. Kein `dialog`, `whiptail` oder Python. |
| R-05 | Muss | Reboot-sicher: Gesten und Einstellungen überdauern Neustart und Neuanmeldung (heute erfüllt, siehe `ANALYSIS-v0.5.md`). |
| R-06 | Muss | Zweisprachig Deutsch/Englisch. Die Systemsprache entscheidet, Englisch ist immer der Fallback (für fehlende Texte und unbekannte Sprachen). Überschreibbar mit `--lang` und `Language`. |
| R-07 | Muss | Kopf, `--version` und `metadata.json` nennen „Enkiedu Development“ und die Lizenz MIT. |
| R-08 | Muss | Version folgt SemVer. `VERSION`, die Konstante im Skript und `metadata.json` stimmen überein. Jede Änderung kommt in `CHANGELOG.md`. |
| R-09 | Muss | Läuft nicht als root und bricht mit einer klaren Meldung ab. |
| R-10 | Muss | Die bestehende Funktion des App-Karussells bleibt mindestens gleich gut, Gefühl und Tempo eingeschlossen. Die Standardwerte reproduzieren v0.5. |

## CLI

| ID | Prio | Anforderung |
|---|---|---|
| C-01 | Muss | `--help`/`-h`/`help` zeigt Übersicht, Befehle, Optionen und Beispiele. |
| C-02 | Muss | `help <KEY>` und `help <Befehl>` zeigen die erweiterten Infos: Typ, Bereich, Standard, aktueller Wert, Wirkung, Beispiel. |
| C-03 | Muss | `list settings` zeigt alle Einstellungen mit aktuellem Wert und Kurztext, `list gestures`, `list views`, `list sources` entsprechend. |
| C-04 | Muss | `get KEY`, `set KEY WERT` (mit Prüfung), `reset KEY` und `reset --all`. |
| C-05 | Muss | `install`, `update`, `uninstall [--purge]`, `status`, `doctor`. |
| C-06 | Muss | `gesture add|remove|enable|disable|show <id>` mit Optionen wie `--fingers 4 --axis horizontal --source activities --view coverswitch`. |
| C-07 | Muss | Ohne Argumente und mit Terminal startet die TUI. Ohne Terminal kommt die Hilfe. |
| C-08 | Muss | Die alten Aufrufe `--set KEY WERT` und `--uninstall` funktionieren weiter. |
| C-09 | Muss | Exit-Codes: `0` ok, `1` Laufzeitfehler, `2` falsche Bedienung (unbekannter Befehl, ungültiger Wert). |
| C-10 | Soll | `--no-color` und `NO_COLOR` werden beachtet. Ohne Terminal gibt es keine Farben. |
| C-11 | Soll | Bash-Vervollständigung über `completion bash`. |

Details und Textentwürfe: `CLI-TUI.md`.

## TUI (Menü im Terminal)

| ID | Prio | Anforderung |
|---|---|---|
| T-01 | Muss | Bedienung mit **Pfeiltasten**: ↑/↓ wählen, ⏎/→ öffnen bzw. Wert ändern, ←/→ Wert verkleinern/vergrößern, Esc/q zurück, `?` erweiterte Hilfe. |
| T-02 | Muss | Klare, ruhige Optik mit Rahmen, Titelzeile mit Version, Fußzeile mit Tastenhilfe und dem Kurztext zum gewählten Eintrag (angelehnt an docpipe, aber schlichter). |
| T-03 | Muss | Menüs: Gesten · Darstellung · Verhalten · Sprache · Status & Diagnose · Installieren/Aktualisieren · Deinstallieren · Beenden. |
| T-04 | Muss | Gesten anlegen, bearbeiten, löschen, an- und ausschalten. Bei Konflikten mit KWins eingebauten Gesten erscheint ein Hinweis (F1). |
| T-05 | Muss | Änderungen werden sofort gespeichert und übernommen: Neuladen des KWin-Skripts, dabei mehrere Änderungen in kurzer Folge zusammenfassen. |
| T-06 | Muss | Das Terminal wird **immer** sauber wiederhergestellt (Cursor, Echo, alternativer Bildschirm), auch bei Strg+C und Fehlern (`trap … EXIT INT TERM`). |
| T-07 | Muss | Kommt mit 80×24 aus und zeichnet bei Größenänderung neu (`WINCH`). |
| T-08 | Soll | Bei Zahlen: Bild↑/Bild↓ ändert in großen Schritten, `e` öffnet die direkte Eingabe. |

## Gesten

| ID | Prio | Anforderung |
|---|---|---|
| G-01 | Muss | Mehrere Gesten, jede mit Fingerzahl (3–5), Achse, Gerät, Quelle, Darstellung und Verhalten (siehe `SETTINGS.md`). |
| G-02 | Muss | Voreinstellung: `windows` = 3 Finger horizontal, Fenster, Icon-Karussell (wie v0.5). |
| G-03 | Muss | Voreinstellung: `activities` = **4 Finger horizontal, KDE-Aktivitäten**, Icon-Karussell mit Aktivitätssymbol und -namen. Loslassen wechselt die Aktivität. |
| G-04 | Muss | Jede Geste lässt sich einzeln an- und ausschalten. Ausgeschaltete Gesten registrieren keinen `SwipeGestureHandler`. |
| G-05 | Muss | Doppelte Kombinationen aus Finger, Achse und Gerät werden abgelehnt. |
| G-06 | Soll | Quelle `desktops` (virtuelle Arbeitsflächen) |
| G-07 | Kann | Pinch-Gesten (`PinchGestureHandler`), z. B. für die Übersicht |

## Quellen (was durchgeblättert wird)

| ID | Prio | Quelle | Elemente | Aktivieren |
|---|---|---|---|---|
| Q-01 | Muss | `windows` | Fenster wie Alt+Tab: zuletzt benutzt zuerst, aktuelle Aktivität, Arbeitsfläche je nach `Scope` | `Workspace.activeWindow = w` |
| Q-02 | Muss | `activities` | `Workspace.activities` (IDs). Namen und Icons per `DBusCall` an `org.kde.ActivityManager` (`/ActivityManager/Activities`, `ActivityName`, `ActivityIcon`). Reihenfolge wie in KWin, Start auf der aktuellen Aktivität (so bleibt die Reihenfolge fest). | `Workspace.currentActivity = id` |
| Q-03 | Soll | `desktops` | `Workspace.desktops` | `Workspace.currentDesktop = d` |

Jede Quelle liefert eine einheitliche Liste von Elementen `{ key, caption, icon, window|null }`
und eine Funktion `activate(item)`. Darstellungen kennen nur diese Elemente.

## Darstellungen

| ID | Prio | View | Beschreibung | Braucht `window` |
|---|---|---|---|---|
| V-01 | Muss | `iconcarousel` | Das Karussell aus v0.5: Icons in einem Band, die Mitte vergrößert mit Glow, Titel darunter | nein |
| V-02 | Muss | `largeicons` | Raster großer Icons (wie die Plasma-Wechsler-Variante „Große Symbole“). Die Position läuft zeilenweise durch, die Auswahl hat einen Rahmen. | nein |
| V-03 | Muss | `thumbnailgrid` | Raster mit Live-Vorschaubildern (`KWinComponents.WindowThumbnail { client: … }`), Icon klein in der Ecke | ja, sonst Icon |
| V-04 | Muss | `coverswitch` | Vorschaubilder in einer Reihe, das mittlere frontal, die seitlichen perspektivisch gedreht (`transform: Rotation { axis.y: 1 }`), optional mit Spiegelung | ja, sonst Icon |
| V-05 | Muss | `flipswitch` | Vorschaubilder schräg hintereinander gestapelt, die Geste blättert durch den Stapel | ja, sonst Icon |

Gemeinsame Schnittstelle aller Views (Details in `ARCHITECTURE.md`): Eingaben `items`,
`position` (real, 0 = Startelement, gerastet), `wrap`, `theme` (Darstellungseinstellungen),
`screenRect`, Ausgabe `implicitWidth/Height`. Eine View enthält **keine** Gestenlogik.

Cover Switch und Flip Switch gibt es in Plasma 6 nur als Alt+Tab-Layouts. Für Skripte
sind sie nicht nutzbar, deshalb werden sie mit Qt Quick nachgebaut, ohne QtQuick3D.

## Dokumentation und Qualität

| ID | Prio | Anforderung |
|---|---|---|
| D-01 | Muss | README mit Installation, Bedienung und Beispielen, zweisprachig oder auf Deutsch mit englischer Kurzfassung |
| D-02 | Muss | Changelog-Eintrag pro Version |
| D-03 | Muss | Sicherheitsaudit am Ende, mit Ergebnis in `SECURITY.md` |
| D-04 | Muss | Funktionsprüfung gegen die Testliste in `ROADMAP.md`: statisch (`bash -n`, `shellcheck`, `qmllint` falls vorhanden) und manuell auf Plasma 6 |
