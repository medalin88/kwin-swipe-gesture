# Architektur v1

Stand: umgesetzt in v1.0.0. Abweichungen vom ersten Entwurf sind im Text markiert (**v1.0.0:**).

Eine Datei, `kwin-swipe-gesture.sh`, in klar getrennten Abschnitten. Jeder Abschnitt ist
ein Modul mit festem Präfix. Module rufen nur Funktionen der Module **über** sich auf, außer
`main`. Es gibt keine globalen veränderlichen Variablen außer dem Zustand der TUI.

```text
kwin-swipe-gesture.sh
├─ 1  Kopf            Shebang, Lizenz, Entwickler, set -euo pipefail, readonly Konstanten
├─ 2  registry        SETTINGS, GESTURE_PRESETS, GESTURE_FIELDS (nur Daten)
├─ 3  i18n            MSG_EN/MSG_DE, msg KEY [args], lang_resolve
├─ 4  term            Farben, say/mark_*/die, UTF-8-Sicherung
├─ 5  registry access registry_field, registry_keys, setting_default, setting_expectation
├─ 6  validation      value_valid, in_range, to_milli, key_known
├─ 7  config          cfg_read/write/delete/get/set/reset, cfg_migrate, cfg_purge
├─ 8  gestures        gesture_add/remove/…, Dublettenprüfung, eingebaute Konflikte
├─ 9  kwin            kwin_call, kwin_reload, kwin_plugin_*, kwin_desktop_grid (busctl)
├─ 10 env             Benutzer, Programme, Wayland, package_installed
├─ 11 package         package_install (atomar), legacy_remove, config_apply
├─ 12 commands        cmd_* für jeden CLI-Befehl, list_*, help_setting
├─ 13 tui             tui_loop (generisch), Screens, Tasten, Zeichnen
├─ 14 qml             eine Funktion pro QML-Datei, QML_FILES, qml_defaults_js
└─ 15 main            app_cleanup, init_language, dispatch, main
```

## Shell-Module

### 1 Kopf
```bash
readonly APP_NAME="kwin-swipe-gesture"   APP_VERSION="1.0.0"
readonly APP_VENDOR="Enkiedu Development" APP_LICENSE="MIT"
readonly PLUGIN_ID="appkarussell"         # bleibt, damit die Konfiguration von v0.5 gilt
readonly CONFIG_GROUP="Script-${PLUGIN_ID}"
readonly SCRIPTS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts"
readonly LEGACY_IDS=(threefingerappswitch threefingerswitcher threefingercarousel)
```

### 2 i18n
- Zwei assoziative Arrays `MSG_EN` und `MSG_DE`, Schlüssel im Stil `help.usage` und
  `setting.GlowStrength.short`.
- `msg KEY [ARG…]`: sucht in der aktiven Sprache, dann in `MSG_EN`, sonst zeigt sie den
  Schlüssel selbst (fällt im Test auf). Platzhalter werden mit `printf` ersetzt. Der Text
  dient dabei nur als Format, Argumente werden nie als Format ausgewertet.
- `lang_detect`: `--lang` → `Language` aus der Konfiguration → `LC_ALL` → `LC_MESSAGES` →
  `LANG`. Beginnt der Wert mit `de`, gilt Deutsch, sonst Englisch.
- Texte in UTF-8 mit echten Umlauten.

### 4 registry (nur Daten)
Ein Eintrag pro Einstellung in einem Array mit `|`-getrennten Feldern:
```bash
# key | type | default | constraint | step | unit | section
SETTINGS=(
  "GlowStrength|int|100|0..100|5|%|appearance"
  "GlowColor|color|highlight||||appearance"
  "Placement|enum|center|center,top,bottom|||appearance"
  "*.Fingers|int|3|3..5|1||gesture"
  …
)
```
- `*.` kennzeichnet Gesten-Schlüssel. Standards je Voreinstellung stehen in `GESTURE_PRESETS`.
- Kurz- und Langtext kommen aus i18n (`setting.<key>.short` / `.long`). So bleiben Daten und
  Text getrennt.
- **v1.0.0:** Views und Quellen sind die Auswahl von `*.View` bzw. `*.Source` im Register
  (keine eigenen Listen). Beschreibungen: `desc.<id>`, Anzeigenamen: `choice.<id>`.
- `step` und `unit` steuern die TUI (←/→) und die Anzeige.
- **v1.0.0:** Das Register wird beim Installieren als `defaults.js` ins QML-Paket geschrieben.
  So kennt das QML dieselben Standards und Bereiche, ohne sie zu duplizieren.
- Zugriff nur über `registry_field KEY FIELD`, `registry_keys [SECTION]`. Kein anderes Modul
  parst das Format selbst.

### 5 config
- `cfg_get KEY` → `kreadconfig6 --file kwinrc --group "$CONFIG_GROUP" --key KEY --default <reg>`
- `cfg_set KEY VALUE` → `cfg_validate` → `kwriteconfig6 …`. Im Fehlerfall Exit 2 mit
  der Meldung `msg err.invalid_value`.
- `cfg_validate KEY VALUE`: nach Typ `bool|int|real|enum|color`, Zahlen per Regex, dann
  Bereichsprüfung. Für `real` ohne `bc`: auf Tausendstel skalieren und als Ganzzahl prüfen.
- `cfg_reset KEY` → `kwriteconfig6 … --delete`
- `cfg_migrate`: v0.5 → v1 (siehe `SETTINGS.md`), danach `ConfigVersion=1`.

### 6 gestures
- Liste in `Gestures`, Schlüssel `<id>.<Feld>`. Eine ID muss `^[a-z][a-z0-9-]{0,23}$` erfüllen,
  denn sie landet in Konfigurationsschlüsseln und Menüs.
- `gesture_conflicts ID` meldet Dubletten untereinander (verboten) und Überschneidungen mit
  KWins eingebauten Gesten (Warnung, F1).

### 7 kwin
Kapselt alle `busctl`-Aufrufe, wie `kwin()` in v0.5: `kwin_is_loaded`, `kwin_unload`,
`kwin_reconfigure`, `kwin_reload` (Entladen → reconfigure → kurz warten → prüfen).
Plugin-Schalter über `kwriteconfig6 --group Plugins --key "${PLUGIN_ID}Enabled"`.

### 8 env
`require_environment`: nicht root, Bash ≥ 5, Befehle vorhanden, `XDG_SESSION_TYPE=wayland`
(sonst Warnung), KWin auf dem Session-Bus erreichbar, Plasma ≥ 6 (`kwin_wayland --version`).
`doctor` gibt jede Prüfung als ✔/✘ aus, ergänzt um F1-Konflikte und `journalctl`-Treffer.

### 9 package
- Schreibt nach `$SCRIPTS_DIR/$PLUGIN_ID/` in ein temporäres Verzeichnis daneben und benennt
  dann atomar um (`mv`). Ein halbes Paket gibt es so nie.
- `contents/ui/main.qml` ist nur der Lader:
  ```qml
  Loader { source: "build-" + KWin.readConfig("BuildId", "") + "/Main.qml" }
  ```
  Der Installer legt jeden Build unter `contents/ui/build-<APP_VERSION>-<Zeitstempel>/` ab,
  setzt `BuildId` und löscht ältere Builds. Die neue URL umgeht den QML-Cache von KWin (F2).
  `KWin` ist eine Context-Property des Skript-Kontexts (`DeclarativeScript`, `scripting.cpp`)
  und damit auch in den per Loader geladenen Dateien sichtbar. Per Quellcode geprüft, auf
  echter Hardware noch zu bestätigen. Der Lader prüft `BuildId` gegen `^[0-9][0-9.-]*$`, damit
  der Pfad im Paket bleibt.

### 10 qml
Eine Shell-Funktion pro QML-Datei, z. B. `qml_controller() { cat <<'EOF' … EOF }`. Alle
Heredocs sind gequotet, nichts wird zur Laufzeit in den QML-Code eingesetzt. Alle Werte
kommen über `KWin.readConfig` herein.

## QML-Struktur (`build-<id>/`)

```text
Main.qml               Wurzel: Config, Instantiator mit einem Switcher pro aktiver Geste
Config.qml             liest alle Schlüssel, prüft gegen defaults.js, rechnet % → Faktor
defaults.js            generiert aus dem Register (Typen, Bereiche, Standards, Presets)
common.js              reine Hilfsfunktionen (Index, Icon/Titel, Randausblendung)
Switcher.qml           eine Geste: ist selbst das Overlay-Fenster (siehe unten) + GestureInput
                       + Controller + Loader für die Quelle
GestureInput.qml       zwei SwipeGestureHandler (beide Richtungen einer Achse) → moved(travel), released()
Controller.qml         Positionslogik aus v0.5: Tempo, Rand-Autoscroll, Einrasten, Loslassen-Erkennung
Overlay.qml            Window (wie v0.5): Hintergrund, Ein-/Ausblenden, Platzierung, View-Loader, Titel
sources/windows.qml
sources/activities.qml
views/iconcarousel.qml
views/largeicons.qml
views/thumbnailgrid.qml
views/coverswitch.qml
views/flipswitch.qml
views/parts/Glow.qml   der Glow aus v0.5, parametrisiert (Stärke, Größe, Farbe)
views/parts/Card.qml   Live-Vorschau oder Icon, für die Vorschau-Views
```

**v1.0.0:** Quellen und Views heißen klein wie ihre ID und werden per URL geladen
(`"views/" + id + ".qml"`). Eine neue View ist deshalb eine neue Datei plus Registereintrag.
Der Titel liegt zentral im Overlay (`textFormat: Text.PlainText`), eine eigene Caption-Datei
gibt es nicht.

**v1.0.0:** `Switcher` hat `Overlay` (ein `Window`) als Wurzel. Ein `Window`, das innerhalb
eines `Item` deklariert ist, bettet Qt 6 in dieses Item ein, und es erscheint nie. Gefunden
wurde das im QML-Test (`tests/qml`).

### Verträge

```text
Source {
  property string scope
  readonly property int minimumCount  // weniger Elemente → kein Overlay
  property int startIndex             // Startelement (Aktivitäten: die aktuelle)
  property var items                  // [{ key, caption, icon, window }]
  function refresh()                  // beim Start einer Geste
  function activate(index)
  signal invalidated()                // z. B. andere Arbeitsfläche → Controller bricht ab
  signal itemRemoved(int index)       // Auswahl bleibt auf demselben Element
}

View {                        // reine Darstellung
  required property QtObject host
  // host.items, host.position (gerastet), host.currentIndex, host.wrap,
  // host.appearance, host.screenRect – alles nur lesen
  implicitWidth / implicitHeight
}

Controller {
  property int count
  property QtObject behavior  // Sensitivity, Detent, Edge*, Timeout …
  property real position      // roh, für finish()
  readonly property real shown // gerastet, für die View
  signal finished(int index)
  signal aborted()
  function move(dx)  function release()
}
```

`Switcher` verdrahtet die Teile:
```text
GestureInput.moved(travel) ─► Controller.move(travel) ─► Overlay.position ─► View
GestureInput.released()    ─► Controller.release() ─► finished(i) ─► Source.activate(i)
Source.invalidated()       ─► Controller.abort()
Source.itemRemoved(i)      ─► Controller.removeAt(i)
```

Die Views werden über `Loader { source: "views/" + viewFileName + ".qml" }` gewählt. Eine
neue View ist eine neue Datei, ein Eintrag in `VIEWS` und zwei Texte.

### Gesten dynamisch erzeugen
`SwipeGestureHandler` registriert sich in `componentComplete()`. Spätere Änderungen an
`fingerCount` oder `direction` wirken **nicht** mehr (siehe `KWIN-API-NOTES.md`).
Deshalb erzeugt `Main.qml` die Switcher mit `Instantiator`/`Repeater` aus der gelesenen
Gestenliste. Jede Konfigurationsänderung lädt das Skript neu (`kwin_reload`).

## Tests

Siehe `tests/README.md`: CLI gegen Testdoubles, QML offscreen gegen Mocks mit Screenshots,
TUI im Pseudo-Terminal.

## Fehlerbehandlung

- Shell: `set -euo pipefail`. Erwartete Fehler gehen über `die "$(msg …)" CODE`. Kein
  `|| true` ohne Kommentar, warum.
- QML: Jede Quelle fängt fehlende Fenster oder Aktivitäten ab (`deleted`, leere Liste) und
  meldet sie über `invalidated()`. Fehler im Log mit dem Präfix `appkarussell:`, damit
  `journalctl --user | grep appkarussell` sie findet.
