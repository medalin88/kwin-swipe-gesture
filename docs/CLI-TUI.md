# CLI und TUI (Spezifikation v1)

Stand: umgesetzt in v1.0.0. Die TUI kommt ohne Zusatzprogramme aus und braucht nur Bash 5.

## Befehle

```text
kwin-swipe-gesture.sh                       TUI (wenn Terminal), sonst Hilfe
kwin-swipe-gesture.sh install               installieren bzw. aktualisieren, Gesten aktivieren
kwin-swipe-gesture.sh update                Alias für install
kwin-swipe-gesture.sh uninstall [--purge]   entfernen; --purge löscht auch die Einstellungen
kwin-swipe-gesture.sh status                installiert? geladen? Version, aktive Gesten
kwin-swipe-gesture.sh doctor                Umgebung und Konflikte prüfen
kwin-swipe-gesture.sh list [settings|gestures|views|sources]
kwin-swipe-gesture.sh get KEY
kwin-swipe-gesture.sh set KEY VALUE
kwin-swipe-gesture.sh reset KEY | --all
kwin-swipe-gesture.sh gesture add ID [--fingers N] [--axis A] [--device D] [--source S] [--view V]
kwin-swipe-gesture.sh gesture remove|enable|disable|show ID
kwin-swipe-gesture.sh help [COMMAND|KEY]
kwin-swipe-gesture.sh --help | -h | --version | -V

Globale Optionen: --lang de|en   --no-color
Kompatibel zu v0.5: --set KEY VALUE   --uninstall
```

## Entwurf `--help` (Deutsch)

```text
kwin-swipe-gesture 1.0.0 – Touchpad-Wischgesten für KDE Plasma 6
Enkiedu Development · MIT

Aufruf:  kwin-swipe-gesture.sh [OPTIONEN] [BEFEHL] [ARGUMENTE]
Ohne Befehl öffnet sich das Menü.

Befehle:
  install            Installieren oder aktualisieren
  uninstall          Entfernen (--purge: auch Einstellungen)
  status             Zustand anzeigen
  doctor             Umgebung und Gestenkonflikte prüfen
  list WAS           settings | gestures | views | sources
  get KEY            Wert anzeigen
  set KEY WERT       Wert setzen (wird geprüft)
  reset KEY|--all    auf Standard zurücksetzen
  gesture …          Gesten verwalten (help gesture)
  help THEMA         Details zu einem Befehl oder einer Einstellung

Optionen:
  --lang de|en       Sprache (Standard: Systemsprache, sonst Englisch)
  --no-color         keine Farben
  -h, --help         diese Hilfe
  -V, --version      Version

Beispiele:
  kwin-swipe-gesture.sh set GlowStrength 60
  kwin-swipe-gesture.sh set windows.View coverswitch
  kwin-swipe-gesture.sh gesture disable activities
  kwin-swipe-gesture.sh help GlowSize
```

## `help KEY`

Format siehe `SETTINGS.md`, Abschnitt „Hilfetext je Einstellung“. Zusätzlich die Zeile
`Aktuell: <wert>`.

## TUI

Reines Bash: `tput` bzw. ANSI-Sequenzen, `read -rsn1` mit Auswertung der Escape-Sequenzen
(`\e[A` ↑, `\e[B` ↓, `\e[C` →, `\e[D` ←, `\e[5~`/`\e[6~` Bild↑/↓). Alternativer Bildschirm
(`tput smcup`/`rmcup`), Cursor aus, Wiederherstellen per `trap … EXIT INT TERM`.

### Tasten

| Taste | Liste/Menü | Wert-Zeile |
|---|---|---|
| ↑ ↓ | Auswahl bewegen | Auswahl bewegen |
| ⏎ / → | Untermenü öffnen | ⏎: bool umschalten, enum weiter, Zahl/Farbe direkt eingeben |
| Leertaste | Geste an/aus | wie ⏎ |
| Entf / `d` | Geste löschen (mit Rückfrage) | – |
| ← → | – | Wert −/+ einen Schritt |
| Bild↑ Bild↓ | Seite | Wert −/+ zehn Schritte |
| `?` | Hilfe zum Eintrag | Langtext der Einstellung |
| `r` | – | auf Standard zurücksetzen |
| Esc / `q` | zurück bzw. beenden | zurück |

### Hauptmenü

```text
╭─ kwin-swipe-gesture 1.0.0 ──────────────────── Enkiedu Development ─╮
│                                                                     │
│   ▸ Gesten                                      2 aktiv             │
│     Darstellung                                                     │
│     Verhalten                                                       │
│     Sprache                                     Deutsch (auto)      │
│     Status & Diagnose                           ✔ geladen           │
│     Installieren / Aktualisieren                                    │
│     Deinstallieren                                                  │
│     Beenden                                                         │
│                                                                     │
├─────────────────────────────────────────────────────────────────────┤
│ Wischgesten anlegen, bearbeiten, an- und ausschalten                │
╰─ ↑↓ wählen  ⏎ öffnen  ? Hilfe  q beenden ───────────────────────────╯
```

### Gesten

```text
╭─ Gesten ────────────────────────────────────────────────────────────╮
│   ▸ [✔] windows      3 Finger ↔  Fenster      Icon-Karussell        │
│     [✔] activities   4 Finger ↔  Aktivitäten  Icon-Karussell    ⚠   │
│     ＋ Neue Geste …                                                 │
├─────────────────────────────────────────────────────────────────────┤
│ ⚠ KWin wechselt mit 4 Fingern ↔ auch die Arbeitsfläche (2 Spalten). │
╰─ ↑↓ wählen  ⏎ bearbeiten  Leertaste an/aus  Entf löschen  q zurück ─╯
```

### Einstellung bearbeiten (Darstellung)

```text
╭─ Darstellung ───────────────────────────────────────────────────────╮
│     Icongröße                         ◂ auto ▸                      │
│     Vergrößerung Auswahl              ◂ 145 % ▸                     │
│   ▸ Glow-Stärke                       ◂ 100 % ▸   ██████████        │
│     Glow-Größe                        ◂ 195 % ▸                     │
│     Glow-Farbe                        ◂ Akzentfarbe ▸               │
│     …                                                               │
├─────────────────────────────────────────────────────────────────────┤
│ Deckkraft des Glows, 0–100 %. Standard 100.                         │
╰─ ←→ ändern  ⏎ eingeben  r Standard  ? mehr  q zurück ───────────────╯
```

Jede Änderung wird sofort gespeichert. Das Neuladen von KWin wird um 400 ms entprellt,
damit Tastenwiederholung nicht Dutzende Reloads auslöst.

### Aufbau des TUI-Moduls

- `tui_run`: Setup, Hauptschleife, Teardown
- `tui_menu TITLE ITEMS…` → gewählter Index (generisch, für alle Listen)
- `tui_edit_setting KEY`: nutzt das Register für Typ und Schritt
- `tui_draw_frame`, `tui_draw_list`, `tui_draw_footer`: reine Zeichenfunktionen
- `tui_read_key` → normalisierte Namen `up down left right enter esc pgup pgdn char:x`

Menüs sind Daten (Arrays), keine eigenen Schleifen. Ein neues Menü bedeutet einen
neuen Array-Eintrag.
