# Tests

Alle Tests laufen ohne KDE: `kreadconfig6`, `kwriteconfig6` und `busctl` werden durch
Testdoubles in `fakebin/` ersetzt, KWin und Kirigami für den QML-Teil durch Mocks in
`qml/mocks/`. Das Skript verweigert root, also als normaler Benutzer starten.

| Test | Aufruf | Prüft |
|---|---|---|
| CLI | `bash tests/cli_test.sh` | Hilfe, Sprache, install/uninstall, set/get/reset, Prüfung, Gesten, Konflikte, Übernahme aus v0.5 |
| QML | `bash tests/qml/run.sh` | Gesten → Auswahl → Aktivierung, Richtungswechsel, Rand-Autoscroll, Fenster schließen, Aktivitäten, alle fünf Darstellungen, `Wrap=false`, HTML im Titel bleibt Text |
| TUI | `python3 tests/tui_test.py LAUNCHER` | Tastenbedienung im Pseudo-Terminal, Wiederherstellung des Terminals |

Der QML-Test braucht `pip install PySide6-Essentials` und speichert Screenshots in
`$SCREENSHOTS` (Standard: ein temporäres Verzeichnis).

Für den TUI-Test ist `LAUNCHER` ein kleines Bash-Skript, das die Umgebung wie in
`cli_test.sh` setzt (`FAKE_ROOT`, `XDG_DATA_HOME`, `PATH` mit `fakebin`) und dann
`kwin-swipe-gesture.sh` ohne Argumente startet.

Die Mocks bilden nur das nach, was das Skript nutzt (siehe `docs/KWIN-API-NOTES.md`).
Echtes Verhalten auf Plasma 6 prüft die manuelle Testliste in `docs/ROADMAP.md`.
