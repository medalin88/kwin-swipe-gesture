# Hinweise für Agenten

Projekt: Touchpad-Wischgesten für KDE Plasma 6 (KWin-Skript), Entwickler **Enkiedu Development**, MIT.

## Zuerst lesen
1. `docs/REQUIREMENTS.md`: was gebaut wird (IDs R-, C-, T-, G-, Q-, V-, D-)
2. `docs/ARCHITECTURE.md`: wie es aufgebaut wird (Module, QML-Verträge)
3. `docs/SETTINGS.md`: alle Einstellungen mit Typ, Bereich und Standard
4. `docs/CLI-TUI.md`: Befehle, Hilfetexte, Menüentwürfe
5. `docs/KWIN-API-NOTES.md`: geprüfte KWin-Fakten. Nichts anderes annehmen, im Quellcode nachsehen.
6. `docs/ANALYSIS-v0.5.md` und `docs/SECURITY.md`: bekannte Probleme und Sicherheitsregeln
7. `docs/ROADMAP.md`: Arbeitspakete in Reihenfolge, Testliste, offene Fragen

## Regeln
- Alles in **einer** Datei `kwin-swipe-gesture.sh`. `legacy/` nicht ändern (Referenz für Verhalten und Gefühl).
- Clean Code: kleine Funktionen, eine Aufgabe, sprechende Namen, Modulpräfixe, keine Duplikate.
  Kommentare nur für das *Warum*.
- Neue Einstellung, View, Quelle oder Geste = Registereintrag + Komponente + DE/EN-Texte. Sonst nichts.
- Standardwerte müssen das Verhalten von v0.5 reproduzieren.
- Sicherheitsregeln aus `docs/SECURITY.md` sind verbindlich (u. a. `Text.PlainText`, kein `eval`).
- Vor jedem Commit: `bash -n` und `shellcheck -x` ohne Befund, dazu `tests/cli_test.sh` und
  `tests/qml/run.sh` grün (als normaler Benutzer, siehe `tests/README.md`). Changelog unter
  `[Unreleased]` ergänzen.
- Versionen: SemVer. `VERSION`, `APP_VERSION` und `metadata.json` synchron halten.
- Unklare Anforderungen beim Auftraggeber erfragen, nicht raten (offene Fragen in `docs/ROADMAP.md`).
