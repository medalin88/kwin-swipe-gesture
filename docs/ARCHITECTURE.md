# Architektur v1 (Zielbild)

Eine Datei, `kwin-swipe-gesture.sh`, in klar getrennten Abschnitten. Jeder Abschnitt ist
ein Modul mit festem Präfix. Module rufen nur Funktionen der Module **über** sich auf, außer
`main`. Es gibt keine globalen veränderlichen Variablen außer dem Zustand der TUI.

```text
kwin-swipe-gesture.sh
├─ 1  Kopf            Shebang, Lizenz, Entwickler, set -euo pipefail, readonly Konstanten
├─ 2  i18n            msg KEY [args]   – Texte DE/EN, Fallback EN
├─ 3  term            Farben, Ausgabe (info/warn/die), tty-Erkennung
├─ 4  registry        Einstellungs-, View-, Quellen-Register (nur Daten)
├─ 5  config          cfg_get/cfg_set/cfg_reset/cfg_validate, Migration
├─ 6  gestures        gesture_add/remove/enable/list, Konfliktprüfung
├─ 7  kwin            kwin_is_loaded/kwin_reload/kwin_enable … (busctl)
├─ 8  env             require_environment, doctor
├─ 9  package         package_write: metadata.json, main.qml (Lader), build-<id>/*.qml
├─ 10 qml             Heredoc-Funktionen, je eine pro QML-Datei
├─ 11 cli             Parser, Befehle, Hilfe
├─ 12 tui             Bildschirm, Tasten, Menüs
└─ 13 main            main "$@"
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
#        key              type  default    constraint          section
SETTINGS=(
  "GlowStrength       |int  |100       |0..100              |appearance"
  "GlowColor          |color|highlight |                    |appearance"
  "Placement          |enum |center    |center,top,bottom   |appearance"
  "*.Fingers          |int  |3         |3..5                |gesture"
  …
)
```
- `*.` kennzeichnet Gesten-Schlüssel. Standards je Voreinstellung stehen in `GESTURE_PRESETS`.
- Kurz- und Langtext kommen aus i18n (`setting.<key>.short` / `.long`). So bleiben Daten und
  Text getrennt.
- `VIEWS=(iconcarousel largeicons thumbnailgrid coverswitch flipswitch)` und
  `SOURCES=(windows activities)` ebenso, jeweils mit i18n-Beschreibung.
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
  **Zu verifizieren:** Ob `KWin.readConfig` im Kontext des Laders verfügbar ist. Sonst als
  `property` an der Wurzel lesen und durchreichen.

### 10 qml
Eine Shell-Funktion pro QML-Datei, z. B. `qml_controller() { cat <<'EOF' … EOF }`. Alle
Heredocs sind gequotet, nichts wird zur Laufzeit in den QML-Code eingesetzt. Alle Werte
kommen über `KWin.readConfig` herein.

## QML-Struktur (`build-<id>/`)

```text
Main.qml               Wurzel: Config lesen, pro aktiver Geste eine Switcher-Instanz
Config.qml             liest alle Schlüssel, prüft und begrenzt sie, rechnet % → Faktor
Switcher.qml           eine Geste = GestureInput + Source + Controller + Overlay(View)
GestureInput.qml       zwei SwipeGestureHandler (beide Richtungen einer Achse) → onMove(dx), onRelease()
Controller.qml         Positionslogik aus v0.5: Tempo, Rand-Autoscroll, Einrasten, Loslassen-Erkennung
Overlay.qml            Window (wie v0.5) mit Hintergrund, Ein-/Ausblenden, Platzierung
sources/WindowSource.qml
sources/ActivitySource.qml
views/IconCarousel.qml
views/LargeIcons.qml
views/ThumbnailGrid.qml
views/CoverSwitch.qml
views/FlipSwitch.qml
views/parts/Glow.qml   der Glow aus v0.5, parametrisiert (Stärke, Größe, Farbe)
views/parts/Caption.qml  Text mit textFormat: Text.PlainText
```

### Verträge

```text
Source {
  property var items          // [{ key, caption, icon, window }]
  function refresh()          // beim Start einer Geste
  function activate(item)
  signal invalidated()        // z. B. Fenster geschlossen, Aktivität gewechselt → Controller bricht ab
}

View {                        // reine Darstellung
  property var items
  property real position      // gerastete Position, 0 = items[0]
  property bool wrap
  property QtObject theme     // Config-Ausschnitt Darstellung
  property rect screenRect
  readonly property int currentIndex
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
GestureInput.moved(dx) ─► Controller.move(dx) ─► View.position
GestureInput.released()─► Controller.release() ─► finished(i) ─► Source.activate(items[i])
Source.invalidated()   ─► Controller.abort()
```

Die Views werden über `Loader { source: "views/" + viewFileName + ".qml" }` gewählt. Eine
neue View ist eine neue Datei, ein Eintrag in `VIEWS` und zwei Texte.

### Gesten dynamisch erzeugen
`SwipeGestureHandler` registriert sich in `componentComplete()`. Spätere Änderungen an
`fingerCount` oder `direction` wirken **nicht** mehr (siehe `KWIN-API-NOTES.md`).
Deshalb erzeugt `Main.qml` die Switcher mit `Instantiator`/`Repeater` aus der gelesenen
Gestenliste. Jede Konfigurationsänderung lädt das Skript neu (`kwin_reload`).

## Fehlerbehandlung

- Shell: `set -euo pipefail`. Erwartete Fehler gehen über `die "$(msg …)" CODE`. Kein
  `|| true` ohne Kommentar, warum.
- QML: Jede Quelle fängt fehlende Fenster oder Aktivitäten ab (`deleted`, leere Liste) und
  meldet sie über `invalidated()`. Fehler im Log mit dem Präfix `appkarussell:`, damit
  `journalctl --user | grep appkarussell` sie findet.
