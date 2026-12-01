# Sicherheit

## Bedrohungsmodell

- Das Skript läuft als normaler Benutzer und schreibt nur in dessen Home
  (`~/.local/share/kwin/scripts`, `~/.config/kwinrc`). Es gibt keine Rechteausweitung und
  keinen Netzwerkzugriff.
- Nicht vertrauenswürdige Eingaben: **Fenstertitel** (setzt jede Anwendung, Browser sogar
  aus Webseiten), **Aktivitätsnamen**, CLI-Argumente, Inhalt von `kwinrc` und
  Umgebungsvariablen (`XDG_DATA_HOME`, `HOME`, `LANG`).
- Das KWin-Skript läuft im Compositor-Prozess. Ein Fehler dort kann die ganze Sitzung
  stören, deshalb defensiv programmieren.

## Audit v0.5.0 (2026-12-01)

| ID | Schwere | Befund | Maßnahme v1 |
|---|---|---|---|
| S-01 | mittel | `Text { text: caption }` mit `AutoText`: HTML im Fenstertitel wird gerendert. Mit `<img src="http://…">` kann eine Webseite einen Netzabruf aus KWin auslösen (Tracking), mit großem Markup das Layout zerstören. | `textFormat: Text.PlainText` für **jeden** fremden Text, zentral in `Caption.qml` |
| S-02 | mittel | Kein Schutz gegen root/sudo (F8): root-eigene Dateien im Home des Benutzers, kaputte spätere Updates | Bei `EUID == 0` abbrechen |
| S-03 | niedrig | `--set` schreibt beliebige Schlüssel und Werte in `[Script-appkarussell]`. Keine Injektion möglich (Argumente gehen getrennt an `kwriteconfig6`), aber Unsinn wird still übernommen. | Nur Schlüssel aus dem Register, Wert geprüft |
| S-04 | niedrig | `rm -rf "${DIR:?}/$ID"` mit `DIR` aus `XDG_DATA_HOME`. Der Pfad ist durch die feste ID begrenzt. Bei einem Symlink an `$DIR/$ID` folgt `rm -rf` dem Link nicht, entfernt nur den Link. | Zusätzlich prüfen: Ziel ist ein Verzeichnis, kein Symlink, gehört dem Benutzer. Erst dann löschen. |
| S-05 | info | Heredocs gequotet, keine Ausführung von Daten, kein `eval`, keine Downloads | beibehalten |
| S-06 | info | Sperrbildschirm: Gesten werden vorher abgefangen (`LockScreenFilter`), Titel werden dort nicht angezeigt | Testfall in der Roadmap |
| S-07 | niedrig | Das Overlay zeigt Fenstertitel auch bei Bildschirmfreigabe bzw. Aufnahme | dokumentieren, kein Handlungsbedarf |

## Regeln für v1 (verbindlich)

1. Kein `eval`, kein `source` von Konfigurationsdateien, keine Ausgabe von Benutzerdaten
   als `printf`-Format (immer `printf '%s' "$x"`).
2. Alle Variablen gequotet. `shellcheck` ohne Warnungen (Ausnahmen begründet per
   `# shellcheck disable=SCxxxx`).
3. Werte nur über das Register prüfen und erst dann schreiben. Gesten-IDs nach
   `^[a-z][a-z0-9-]{0,23}$`.
4. QML: fremder Text nur als `PlainText`. Keine `Qt.openUrlExternally`, kein `XMLHttpRequest`,
   kein Laden von Ressourcen anhand von Daten. Icons nur über `Kirigami.Icon` aus `window.icon`
   bzw. dem Icon-Namen der Aktivität.
5. Temporäre Dateien mit `mktemp -d` im Zielverzeichnis, Aufräumen per `trap`.
6. Paket atomar ersetzen (Temp-Verzeichnis + `mv`). Rechte `umask 022`, Dateien `0644`.
7. Am Ende von v1 ein erneutes Audit mit Ergebnis in diesem Dokument (D-03).

## Audit v1.0.0 (2026-12-01)

Geprüft: `kwin-swipe-gesture.sh` (Shell und eingebettetes QML), statisch und mit den Tests in
`tests/`. Werkzeuge: `shellcheck 0.11` ohne Befund, `qmllint` (Qt 6.12) ohne Fehler (nur
Typ-Hinweise zu `var`-Eigenschaften), manuelle Durchsicht nach den Regeln oben.

| ID | Ergebnis | Nachweis |
|---|---|---|
| S-01 | **behoben.** Titel nur als `Text.PlainText` (eine Stelle, `Overlay.qml`). Vorschaukarten zeigen keinen Text. | QML-Test: Titel `<b>GIMP</b><img src=…>` erscheint wörtlich (`docs/img/custom-nowrap.png`) |
| S-02 | **behoben.** Abbruch bei `EUID == 0` vor jedem Befehl außer `--help`/`--version` | CLI-Test (als root: Exit 2) |
| S-03 | **behoben.** Nur Schlüssel aus dem Register und von bestehenden Gesten. Werte nach Typ, Bereich und Auswahl geprüft, Gesten-IDs nach Muster. | CLI-Test |
| S-04 | **behoben.** `safe_remove_dir`: Symlinks werden nur entfernt, gelöscht wird nur ein eigenes Verzeichnis | Code-Review |
| S-05 | beibehalten: kein `eval`, kein `source`, keine Downloads, alle Heredocs gequotet | `grep`, Code-Review |
| S-06 | unverändert sicher (KWin filtert Gesten auf dem Sperrbildschirm) | KWin-Quellcode |
| S-07 | offen (info): Titel sind bei Bildschirmfreigabe sichtbar. Möglich wäre eine Option über `Workspace.screenCaptureActive`. | – |

Neu in v1 und geprüft:

| ID | Thema | Bewertung |
|---|---|---|
| S-08 | `main.qml` lädt `build-<BuildId>/Main.qml`. Ein manipuliertes `BuildId` hätte eine Datei außerhalb des Pakets laden können. | **behoben:** Muster `^[0-9][0-9.-]*$`, ohne `/`. Eine Grenze zwischen Rechten gibt es ohnehin nicht, wer `kwinrc` schreiben kann, kann auch Skripte installieren. |
| S-09 | Quellen- und View-Dateien werden per URL aus Konfigurationswerten geladen | Werte sind Auswahlwerte, in `Config.qml` gegen `defaults.js` geprüft |
| S-10 | Aktivitäts-Icons von D-Bus an `Kirigami.Icon` (würde URLs laden) | **behoben:** nur Icon-Namen oder lokale absolute Pfade (`safeIcon`) |
| S-11 | `doctor` gibt Journal-Zeilen aus, die fremden Text enthalten können (Terminal-Escapes) | **behoben:** Steuerzeichen werden vor der Ausgabe entfernt |
| S-12 | TUI führt Menüaktionen aus Daten aus | Aktionen stammen nur aus der konstanten Tabelle `TUI_MAIN_MENU`. Argumente sind Abschnittsnamen oder geprüfte Gesten-IDs, ohne `eval`. |
| S-13 | Paketinstallation | `mktemp -d` im Zielverzeichnis, `umask 022`, Austausch per `mv`, Aufräumen per `trap` auch bei Abbruch |
| S-14 | `XDG_DATA_HOME` relativ | wird gemäß XDG-Spezifikation ignoriert |
| S-15 | `printf`-Formate | Formate nur aus den eigenen Textarrays, Benutzerdaten immer als Argument (`%s`) |

Ergebnis: keine offenen Befunde mit Schweregrad niedrig oder höher. S-07 bleibt als Hinweis.
