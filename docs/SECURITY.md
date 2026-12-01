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
