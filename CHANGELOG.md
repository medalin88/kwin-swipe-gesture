# Changelog

Alle nennenswerten Änderungen an diesem Projekt werden hier festgehalten.
Format: [Keep a Changelog](https://keepachangelog.com/de/1.1.0/),
Versionierung: [Semantic Versioning](https://semver.org/lang/de/).

## [Unreleased]

## [1.0.0] – 2026-12-01

Neuaufbau als eine Datei `kwin-swipe-gesture.sh` (Installer, CLI, Menü, eingebettetes QML).

### Hinzugefügt
- Mehrere Gesten, einzeln an- und ausschaltbar. Voreinstellung: `windows` (3 Finger seitlich)
  und `activities` (4 Finger seitlich, KDE-Aktivitäten mit Name und Icon).
- Darstellungen `iconcarousel` (wie 0.5), `largeicons`, `thumbnailgrid`, `coverswitch`, `flipswitch`.
- 34 Einstellungen mit Typ, Bereich und Prüfung, u. a. Glow (Stärke, Größe, Farbe), Icongröße,
  Hintergrund, Lage, Bildschirm, Einrasten, Rand-Autoscroll, Endlos-Liste, Fenster aller Arbeitsflächen.
- CLI: `install`, `uninstall [--purge]`, `status`, `doctor`, `list`, `get`, `set`, `reset`,
  `gesture add|remove|enable|disable|show`, `help [Befehl|Einstellung]`, `--version`.
- Menü im Terminal mit Pfeiltasten, Hilfe pro Einstellung, sofortiges Übernehmen.
- Deutsch und Englisch nach Systemsprache, Englisch als Fallback, `--lang`.
- Warnung bei Konflikten mit KWins eingebauten Gesten.
- Übernahme der Einstellungen aus 0.5.
- Updates greifen ohne Neuanmelden (eigenes Build-Verzeichnis pro Installation).
- Tests: CLI gegen Testdoubles, QML offscreen gegen Mocks mit Screenshots, TUI im Pseudo-Terminal.
- Dokumentation in `docs/`, `AGENTS.md`.

### Geändert
- Autor in `metadata.json`: Enkiedu Development.
- Zeitlimit misst Zeit ohne Ereignisse und ist einstellbar (`Timeout`).
- Schließt sich während der Geste ein Fenster, bleibt die Auswahl auf demselben Fenster.

### Sicherheit
- Fenstertitel werden nur als Text dargestellt, nicht als HTML (S-01).
- Abbruch bei Ausführung als root (S-02), Prüfung aller Werte (S-03), sicheres Löschen (S-04).
- Prüfung von `BuildId` und Aktivitäts-Icons, bereinigte Logausgabe (S-08, S-10, S-11).

## [0.5.0] – 2026-12-01

Erste Version im Repository. Übernommen unverändert als `legacy/install-v0.5.0.sh`
(intern `"Version": "5"` in `metadata.json`, entstanden in vier Vorgänger-Iterationen
mit den IDs `threefingerappswitch`, `threefingerswitcher`, `threefingercarousel`).

### Funktionen
- KWin-Skript (Plasma 6, QML) `appkarussell`: 3 Finger seitlich wischen öffnet ein
  App-Karussell mit Icons; das Icon in der Mitte ist ausgewählt (vergrößert, Glow).
- Die Liste folgt den Fingern, leichtes Einrasten an jedem Icon.
- Am Ende der Wischstrecke läuft die Liste automatisch weiter, solange die Finger liegen.
- Loslassen aktiviert das Fenster in der Mitte.
- Reihenfolge wie Alt+Tab (zuletzt benutzt zuerst), nur aktuelle Arbeitsfläche/Aktivität.
- Einstellungen `Sensitivity`, `AutoSensitivity`, `Invert` in `kwinrc`.
- Installer mit `--set KEY WERT` und `--uninstall`; entfernt Vorgängerversionen.

[Unreleased]: https://github.com/medalin88/kwin-swipe-gesture/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/medalin88/kwin-swipe-gesture/compare/v0.5.0...v1.0.0
[0.5.0]: https://github.com/medalin88/kwin-swipe-gesture/releases/tag/v0.5.0
