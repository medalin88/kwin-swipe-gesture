# kwin-swipe-gesture

Touchpad-Wischgesten für KDE Plasma 6 (KWin-Skript, Wayland).
3 Finger seitlich wischen öffnet ein App-Karussell, loslassen wechselt zum Fenster in der Mitte.

Entwickler: **Enkiedu Development** · Lizenz: MIT · Version: siehe [`VERSION`](VERSION)

*English summary: touchpad swipe gestures for KDE Plasma 6. Swipe with three fingers to get
an app carousel; lift your fingers to switch to the centred window. Version 1.0 (planned)
adds a bilingual CLI/TUI, more views and an activity switcher on four fingers.*

## Stand

| Version | Datei | Status |
|---|---|---|
| 0.5.0 | [`legacy/install-v0.5.0.sh`](legacy/install-v0.5.0.sh) | funktioniert, Ausgangsbasis |
| 1.0.0 | `kwin-swipe-gesture.sh` | geplant, siehe [`docs/ROADMAP.md`](docs/ROADMAP.md) |

## v0.5.0 benutzen

```bash
bash legacy/install-v0.5.0.sh                       # installieren
bash legacy/install-v0.5.0.sh --set Sensitivity 1.5 # Einstellung ändern
bash legacy/install-v0.5.0.sh --uninstall           # entfernen
```

Einstellungen in v0.5: `Sensitivity` (1.0), `AutoSensitivity` (true), `Invert` (false).
Ein `--help` gibt es in v0.5 nicht.

## Dokumentation

| Datei | Inhalt |
|---|---|
| [`docs/ANALYSIS-v0.5.md`](docs/ANALYSIS-v0.5.md) | Funktionsprüfung von v0.5, Reboot-Sicherheit, Befunde |
| [`docs/REQUIREMENTS.md`](docs/REQUIREMENTS.md) | Anforderungen v1.0 |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Aufbau des Skripts und des QML-Teils |
| [`docs/SETTINGS.md`](docs/SETTINGS.md) | alle Einstellungen mit Bereichen und Standards |
| [`docs/CLI-TUI.md`](docs/CLI-TUI.md) | Befehle, Hilfe, Menü |
| [`docs/KWIN-API-NOTES.md`](docs/KWIN-API-NOTES.md) | geprüfte Fakten zur KWin-API |
| [`docs/SECURITY.md`](docs/SECURITY.md) | Sicherheitsaudit und -regeln |
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | Arbeitspakete, Testliste, offene Fragen |
| [`AGENTS.md`](AGENTS.md) | Einstieg für Entwickler und Agenten |
