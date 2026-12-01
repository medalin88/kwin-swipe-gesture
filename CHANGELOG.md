# Changelog

Alle nennenswerten Änderungen an diesem Projekt werden hier festgehalten.
Format: [Keep a Changelog](https://keepachangelog.com/de/1.1.0/),
Versionierung: [Semantic Versioning](https://semver.org/lang/de/).

## [Unreleased]

### Hinzugefügt
- Dokumentation für v1.0: Analyse von v0.5, Anforderungen, Architektur, Einstellungen,
  CLI/TUI, geprüfte KWin-API-Fakten, Sicherheitsaudit, Roadmap (`docs/`), `AGENTS.md`.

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

[Unreleased]: https://github.com/medalin88/kwin-swipe-gesture/compare/v0.5.0...HEAD
[0.5.0]: https://github.com/medalin88/kwin-swipe-gesture/releases/tag/v0.5.0
