# Roadmap, Arbeitspakete, Tests

## Stand v1.0.0

Alle Pakete 1–10 sind umgesetzt. Automatisch geprüft (`tests/`): CLI (26 Fälle),
QML offscreen gegen Mocks (17 Fälle, Screenshots in `docs/img/`), TUI im Pseudo-Terminal.
**Noch nicht geprüft ist echte Hardware.** Die manuelle Testliste unten ist der nächste
Schritt. Zuerst: Wird das Overlay angezeigt? Greift ein Update ohne Neuanmelden (F2)?
Liefert `DBusCall` die Namen der Aktivitäten?

## Arbeitspakete v1.0

| # | Paket | Anforderungen | Ergebnis |
|---|---|---|---|
| 1 | Gerüst: Kopf, i18n, term, `main`, `--help`/`--version` | R-01, R-06, R-07, C-01 | Skript startet, Hilfe zweisprachig |
| 2 | Register und config: get/set/reset/list/help KEY, Prüfung, Migration | R-03, C-02–C-04, C-09 | Einstellungen per CLI |
| 3 | kwin und env: install/uninstall/status/doctor, root-Sperre | R-04, R-09, C-05 | Ersetzt den Installer von v0.5 |
| 4 | package und Lader mit `BuildId` | F2 | Updates ohne Neuanmelden (verifizieren!) |
| 5 | QML zerlegen: Config, GestureInput, Controller, Overlay, WindowSource, IconCarousel. Verhalten wie v0.5 | R-10, V-01, Q-01 | Gleiches Gefühl wie v0.5, nur modular |
| 6 | Darstellung parametrisieren (Glow usw.) | SETTINGS Darstellung | Alle Einstellungen wirken |
| 7 | Mehrere Gesten und ActivitySource, Voreinstellung `activities` | G-01–G-05, Q-02 | 4 Finger = Aktivitäten |
| 8 | Views largeicons, thumbnailgrid, coverswitch, flipswitch | V-02–V-05 | wählbar je Geste |
| 9 | TUI | T-01–T-08 | Menü |
| 10 | README, Changelog 1.0.0, Sicherheitsaudit, Tag `v1.0.0` | D-01–D-04 | Release |

## Testliste (manuell auf Plasma 6, Wayland)

Installation
- [ ] Neuinstallation: `status` meldet „geladen“, die Geste funktioniert sofort
- [ ] Update von v0.5: alte Einstellungen übernommen, funktioniert ohne Neuanmelden (F2)
- [ ] Update v1 → v1.x ohne Neuanmelden
- [ ] Neustart: Gesten funktionieren weiterhin
- [ ] `uninstall`: Gesten weg. `--purge`: `kwinrc` sauber
- [ ] `sudo …` bricht mit Meldung ab. In einer X11-Sitzung kommt eine Warnung.

Fenster-Karussell (wie v0.5)
- [ ] Wischen öffnet das Overlay ab etwa 6 px, Liste folgt den Fingern, Einrasten spürbar
- [ ] Richtungswechsel über den Startpunkt schließt das Overlay **nicht**
- [ ] Am Rand: Liste läuft nach 250 ms weiter. Etwas zurück → hält an.
- [ ] Loslassen aktiviert das Fenster in der Mitte, auch nach Rand-Autoscroll
- [ ] Ein Fenster: kein Laufen, Loslassen bleibt beim Fenster. Kein Fenster: kein Overlay.
- [ ] Fenster schließt während der Geste: keine Abstürze, Auswahl springt nicht
- [ ] Mehrere Bildschirme: Overlay auf dem aktiven bzw. primären Bildschirm
- [ ] Fenstertitel `<b>x</b><img src="http://example.invalid/x.png">` wird als Text angezeigt (S-01)
- [ ] Übersicht offen: keine Reaktion
- [ ] Mit 2 Arbeitsflächen nebeneinander: Verhalten dokumentiert, `doctor` warnt (F1)

Aktivitäten
- [ ] 4 Finger zeigt alle Aktivitäten mit Name und Icon, die aktuelle in der Mitte
- [ ] Loslassen wechselt die Aktivität
- [ ] Nur eine Aktivität: kein Overlay

Einstellungen und CLI
- [ ] Jede Einstellung aus `SETTINGS.md`: gültiger Wert wirkt, ungültiger → Exit 2 mit Meldung
- [ ] `LANG=de_DE.UTF-8` → Deutsch, `LANG=fr_FR.UTF-8` → Englisch, `--lang en` überschreibt
- [ ] `--set`/`--uninstall` (v0.5-Syntax) funktionieren

TUI
- [ ] Alle Tasten aus `CLI-TUI.md`. Strg+C stellt das Terminal sauber wieder her.
- [ ] 80×24 und Größenänderung

Statisch
- [x] `bash -n`, `shellcheck -x` ohne Befund
- [x] `qmllint` auf die installierten QML-Dateien (`pyside6-qmllint -I tests/qml/mocks …` im Build-Verzeichnis)

## Offene Fragen

| # | Frage | Annahme bis zur Antwort |
|---|---|---|
| 1 | Produktname bzw. Dateiname: `kwin-swipe-gesture.sh`? Die Plugin-ID bleibt `appkarussell` wegen der Kompatibilität. | ja |
| 2 | Wie sieht das docpipe-Menü aus (Screenshot)? | Entwurf in `CLI-TUI.md` |
| 3 | F1: Ist die doppelte Auslösung mit KWins Arbeitsflächengeste akzeptabel, wenn `doctor` und die TUI warnen? Oder soll die Standardgeste für Aktivitäten eine andere sein? Hinweis: 4 Finger hoch/runter belegt KWins Übersicht. | Warnen, Voreinstellung bleibt 4 Finger horizontal |
| 4 | Darstellung global oder pro Geste? | global, die View pro Geste |
| 5 | Sollen Titel bei Bildschirmfreigabe ausgeblendet werden (S-07)? | nein |

## Ideen nach v1.0

- Quelle `desktops` (G-06), Pinch-Gesten (G-07)
- Darstellung pro Geste statt global
- `completion bash` (C-11), direkte Zahleneingabe mit `e` in der TUI (T-08, derzeit über ⏎)
