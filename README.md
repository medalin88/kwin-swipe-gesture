# kwin-swipe-gesture

Touchpad-Wischgesten für KDE Plasma 6 (KWin-Skript, Wayland).
Seitlich mit 3 Fingern wischen öffnet ein App-Karussell, mit 4 Fingern die KDE-Aktivitäten.
Loslassen wechselt zum Element in der Mitte. Fünf Darstellungen, alles einstellbar über
Kommandozeile oder ein Menü im Terminal, auf Deutsch und Englisch.

Entwickler: **Enkiedu Development** · Lizenz: MIT · Version: siehe [`VERSION`](VERSION)

*English: touchpad swipe gestures for KDE Plasma 6. Three fingers sideways show an app
carousel, four fingers your activities; lift to switch. Five views, a bilingual CLI and a
terminal menu. Run `kwin-swipe-gesture.sh --help`.*

![Icon-Karussell](docs/img/iconcarousel.png)

## Installation

```bash
bash kwin-swipe-gesture.sh install
```

Als normaler Benutzer ausführen, nicht mit `sudo`. Benötigt Plasma 6 unter Wayland, Bash 5,
`busctl`, `kreadconfig6` und `kwriteconfig6` (gehören zu Plasma bzw. systemd).
Wer von Version 0.5 umsteigt, meldet sich danach einmal ab und wieder an. Die alten
Einstellungen werden übernommen.

## Bedienung

| Geste | Wirkung |
|---|---|
| 3 Finger seitlich | Fenster-Karussell (wie Alt+Tab, zuletzt benutzte zuerst) |
| 4 Finger seitlich | Aktivitäten wechseln |
| Finger am Ende der Strecke liegen lassen | Liste läuft weiter; etwas zurück hält sie an |
| Loslassen | zum Element in der Mitte wechseln |

## Einstellen

Menü (Pfeiltasten, ⏎, `?` für Hilfe, `q` zurück):

```bash
bash kwin-swipe-gesture.sh
```

Oder direkt:

```bash
bash kwin-swipe-gesture.sh set GlowStrength 60
bash kwin-swipe-gesture.sh set windows.View coverswitch
bash kwin-swipe-gesture.sh gesture add swipe-up --fingers 3 --axis vertical --view thumbnailgrid
bash kwin-swipe-gesture.sh help GlowSize
bash kwin-swipe-gesture.sh doctor
```

Alle Einstellungen mit Bereich und Standard: `list settings` oder
[`docs/SETTINGS.md`](docs/SETTINGS.md).

### Darstellungen

| `iconcarousel` | `largeicons` | `thumbnailgrid` |
|---|---|---|
| ![](docs/img/iconcarousel.png) | ![](docs/img/largeicons.png) | ![](docs/img/thumbnailgrid.png) |

| `coverswitch` | `flipswitch` |
|---|---|
| ![](docs/img/coverswitch.png) | ![](docs/img/flipswitch.png) |

*Die Bilder stammen aus dem automatischen Test mit Platzhalter-Icons und -Fenstern.*

## Bekannte Einschränkung

KWin wechselt mit 3 und 4 Fingern seitlich auch selbst die Arbeitsfläche, sobald mehrere
Arbeitsflächen nebeneinander liegen. Beide Aktionen laufen dann gleichzeitig. `doctor` und
das Menü warnen in diesem Fall. Abhilfe: Arbeitsflächen untereinander anordnen oder die
Geste auf andere Finger legen.

## Entfernen

```bash
bash kwin-swipe-gesture.sh uninstall           # Einstellungen bleiben
bash kwin-swipe-gesture.sh uninstall --purge   # auch Einstellungen löschen
```

## Dokumentation und Tests

| Datei | Inhalt |
|---|---|
| [`docs/REQUIREMENTS.md`](docs/REQUIREMENTS.md) | Anforderungen |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Aufbau des Skripts und des QML-Teils |
| [`docs/SETTINGS.md`](docs/SETTINGS.md) | alle Einstellungen |
| [`docs/CLI-TUI.md`](docs/CLI-TUI.md) | Befehle, Hilfe, Menü |
| [`docs/KWIN-API-NOTES.md`](docs/KWIN-API-NOTES.md) | geprüfte Fakten zu KWin und Qt |
| [`docs/SECURITY.md`](docs/SECURITY.md) | Sicherheitsaudits v0.5 und v1.0 |
| [`docs/ANALYSIS-v0.5.md`](docs/ANALYSIS-v0.5.md) | Analyse der Vorgängerversion |
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | Stand, Testliste, offene Fragen |
| [`tests/README.md`](tests/README.md) | automatische Tests |
| [`AGENTS.md`](AGENTS.md) | Einstieg für Entwickler und Agenten |

Version 0.5 liegt unverändert unter [`legacy/`](legacy/install-v0.5.0.sh).
