#!/usr/bin/env bash
# kwin-swipe-gesture – touchpad swipe gestures for KDE Plasma 6 (KWin script)
# Copyright (c) 2026 Enkiedu Development · MIT License (see LICENSE)
#
# One file: installer, CLI, terminal menu and the embedded KWin script (QML).
# Documentation: docs/ in the repository; overview: kwin-swipe-gesture.sh --help
set -euo pipefail

# ═══ 1 Constants ═════════════════════════════════════════════════════════════

readonly APP_NAME="kwin-swipe-gesture"
readonly APP_VERSION="1.0.0"
readonly APP_VENDOR="Enkiedu Development"
readonly APP_LICENSE="MIT"
readonly SCRIPT_NAME="${0##*/}"

# Kept from v0.5 so existing settings and the plugin switch stay valid.
readonly PLUGIN_ID="appkarussell"
readonly CONFIG_FILE="kwinrc"
readonly CONFIG_GROUP="Script-${PLUGIN_ID}"
readonly CONFIG_VERSION="1"
# The XDG spec says to ignore a relative XDG_DATA_HOME.
if [[ ${XDG_DATA_HOME:-} == /* ]]; then DATA_HOME=$XDG_DATA_HOME; else DATA_HOME="$HOME/.local/share"; fi
readonly DATA_HOME
readonly SCRIPTS_DIR="${DATA_HOME}/kwin/scripts"
readonly PACKAGE_DIR="${SCRIPTS_DIR}/${PLUGIN_ID}"
readonly LEGACY_IDS=(threefingerappswitch threefingerswitcher threefingercarousel)
readonly LEGACY_KEYS=(Sensitivity AutoSensitivity Invert)
readonly INTERNAL_KEYS=(Gestures BuildId ConfigVersion)

readonly GESTURE_ID_PATTERN='^[a-z][a-z0-9-]{0,23}$'
readonly UNSET_MARKER="__unset__"
readonly EXIT_RUNTIME=1
readonly EXIT_USAGE=2

# ═══ 2 Registry (data only) ══════════════════════════════════════════════════
# key | type | default | constraint | step | unit | section
# "*." marks per-gesture keys (stored as <gesture-id>.<Field>).
readonly -a SETTINGS=(
  "Language|enum|auto|auto,de,en|||general"
  "IconSize|int|0|0..256|4|px|appearance"
  "FocusScale|int|145|100..250|5|%|appearance"
  "Spacing|int|150|100..300|5|%|appearance"
  "VisibleItems|int|9|3..15|1||appearance"
  "GlowEnabled|bool|true||||appearance"
  "GlowStrength|int|100|0..100|5|%|appearance"
  "GlowSize|int|195|100..300|5|%|appearance"
  "GlowColor|color|highlight||||appearance"
  "BackgroundOpacity|int|90|0..100|5|%|appearance"
  "CornerRadius|int|26|0..64|2|px|appearance"
  "ShowCaption|bool|true||||appearance"
  "FadeDuration|int|140|0..1000|20|ms|appearance"
  "Placement|enum|center|center,top,bottom|||appearance"
  "Screen|enum|active|active,primary|||appearance"
  "Detent|int|55|0..90|5|%|behavior"
  "EdgeScroll|bool|true||||behavior"
  "EdgeDelay|int|250|0..2000|50|ms|behavior"
  "EdgeSpeedMin|int|25|5..200|5|/10 s|behavior"
  "EdgeSpeedMax|int|50|5..200|5|/10 s|behavior"
  "EdgeRamp|int|1200|0..5000|100|ms|behavior"
  "Timeout|int|15|5..120|5|s|behavior"
  "StartThreshold|int|6|1..50|1|px|behavior"
  "*.Enabled|bool|true||||gesture"
  "*.Fingers|int|3|3..5|1||gesture"
  "*.Axis|enum|horizontal|horizontal,vertical|||gesture"
  "*.Device|enum|touchpad|touchpad,touchscreen|||gesture"
  "*.Source|enum|windows|windows,activities|||gesture"
  "*.View|enum|iconcarousel|iconcarousel,largeicons,thumbnailgrid,coverswitch,flipswitch|||gesture"
  "*.Sensitivity|real|1.0|0.2..5.0|0.1||gesture"
  "*.AutoSensitivity|bool|true||||gesture"
  "*.Invert|bool|false||||gesture"
  "*.Wrap|bool|true||||gesture"
  "*.Scope|enum|desktop|desktop,all|||gesture"
)

# Preset gestures: id | Field=value … (fields not named use the registry default)
readonly -a GESTURE_PRESETS=(
  "windows|Fingers=3 Source=windows"
  "activities|Fingers=4 Source=activities"
)
readonly DEFAULT_GESTURES="windows,activities"
readonly -a GESTURE_FIELDS=(Enabled Fingers Axis Device Source View Sensitivity AutoSensitivity Invert Wrap Scope)
readonly -a COLOR_PRESETS=(highlight "#ffffff" "#3daee9" "#f67400" "#da4453" "#27ae60")

# ═══ 3 i18n ══════════════════════════════════════════════════════════════════

UI_LANG="en"
declare -A MSG_EN=() MSG_DE=()

MSG_EN=(
  [help.usage]="%s %s – touchpad swipe gestures for KDE Plasma 6\n%s · %s\n\nUsage:  %s [OPTIONS] [COMMAND] [ARGUMENTS]\nWithout a command the menu opens.\n\nCommands:\n  install            install or update\n  uninstall          remove (--purge: settings as well)\n  status             show state\n  doctor             check environment and gesture conflicts\n  list WHAT          settings | gestures | views | sources\n  get KEY            show a value\n  set KEY VALUE      set a value (validated)\n  reset KEY|--all    back to default\n  gesture …          manage gestures (help gesture)\n  help TOPIC         details on a command or a setting\n\nOptions:\n  --lang de|en       language (default: system language, else English)\n  --no-color         no colours\n  -h, --help         this help\n  -V, --version      version\n\nExamples:\n  %s set GlowStrength 60\n  %s set windows.View coverswitch\n  %s gesture disable activities\n  %s help GlowSize\n"
  [help.cmd.install]="install | update\n  Installs the KWin script or updates it, takes over v0.5 settings,\n  creates the preset gestures and loads the script.\n"
  [help.cmd.uninstall]="uninstall [--purge]\n  Disables and removes the KWin script. --purge also deletes all settings.\n"
  [help.cmd.status]="status\n  Shows whether the script is installed, enabled and loaded, and lists the gestures.\n"
  [help.cmd.doctor]="doctor\n  Checks user, Bash, required programs, Wayland, KWin and conflicts with\n  KWin's built-in gestures, and shows recent log messages.\n"
  [help.cmd.list]="list settings | gestures | views | sources\n  Lists settings with current values, gestures, views or sources.\n"
  [help.cmd.get]="get KEY\n  Prints the current value. Gesture keys: <gesture>.<Field>, e.g. windows.Fingers.\n"
  [help.cmd.set]="set KEY VALUE\n  Validates and stores a value, then reloads the script.\n  Example: set windows.Sensitivity 1.5\n"
  [help.cmd.reset]="reset KEY | --all\n  Sets one key back to its default, or all settings and gestures.\n"
  [help.cmd.gesture]="gesture add ID [--fingers N] [--axis A] [--device D] [--source S] [--view V]\ngesture remove | enable | disable | show ID\n  Manages gestures. Without --fingers/--axis, add picks the first free combination.\n  An ID has 1–24 characters: a–z, 0–9 and '-', starting with a letter.\n"
  [help.cmd.help]="help [COMMAND|KEY]\n  Shows the overview or details on a command or setting.\n"
  [help.setting.head]="%s  (%s, default %s)\n"
  [help.setting.range]="  Range: %s\n"
  [help.setting.current]="  Current: %s\n"
  [help.setting.example]="  Example: %s set %s %s\n"
  [help.gesture_key]="  Per gesture: use <gesture>.%s, e.g. windows.%s\n"

  [err.unknown_command]="Unknown command: %s (see --help)"
  [err.unknown_option]="Unknown option: %s"
  [err.unknown_key]="Unknown setting: %s (see list settings)"
  [err.unknown_topic]="No help for: %s"
  [err.unknown_gesture]="Unknown gesture: %s"
  [err.invalid_value]="Invalid value for %s: '%s' – expected %s"
  [err.missing_args]="Missing arguments (see help %s)"
  [err.root]="Please run as your normal user, not as root or with sudo."
  [err.bash]="Bash 5 or newer is required."
  [err.missing_command]="Required program not found: %s"
  [err.no_tty]="The menu needs a terminal. See --help."
  [err.gesture_id]="Invalid gesture id '%s': 1–24 characters a–z, 0–9, '-', starting with a letter"
  [err.gesture_exists]="Gesture already exists: %s"
  [err.gesture_duplicate]="%s would use the same fingers, axis and device as gesture '%s'"
  [err.no_free_combination]="No free finger/axis combination left for %s"
  [err.unsafe_path]="Refusing to remove %s: not a directory owned by you"
  [err.lang]="Unknown language: %s (de or en)"

  [info.installed]="Installed to: %s"
  [info.loaded]="Script is running."
  [info.not_loaded]="KWin did not load the script. Show errors with: journalctl --user -b | grep -i %s"
  [info.kwin_unreachable]="KWin is not reachable; the script loads at the next login."
  [info.relogin_once]="Version 0.5 is still active in this session. Log out and back in once."
  [info.legacy_removed]="Removed old version '%s'."
  [info.migrated]="Took over settings from version 0.5."
  [info.removed]="Removed."
  [info.purged]="Settings deleted."
  [info.saved]="%s = %s"
  [info.saved_not_installed]="Saved. Takes effect after install."
  [info.gesture_added]="Gesture '%s' added: %s"
  [info.gesture_removed]="Gesture '%s' removed."
  [info.reset_all]="All settings reset."

  [warn.not_wayland]="Not a Wayland session: KWin only receives touchpad gestures on Wayland."
  [conflict.desktops]="KWin switches virtual desktops with this gesture as well (more than one desktop in that direction)."
  [conflict.overview]="KWin opens the overview or desktop grid with this gesture as well."

  [status.package]="Package"
  [status.plugin]="Plugin"
  [status.kwin]="KWin"
  [status.gestures]="Gestures"
  [status.installed]="installed (%s)"
  [status.not_installed]="not installed"
  [status.enabled]="enabled"
  [status.disabled]="disabled"
  [status.loaded]="loaded"
  [status.not_loaded]="not loaded"
  [status.unreachable]="not reachable"
  [status.none]="none"

  [doctor.user]="normal user"
  [doctor.bash]="Bash %s"
  [doctor.command]="program %s"
  [doctor.wayland]="Wayland session"
  [doctor.kwin]="KWin reachable over D-Bus"
  [doctor.package]="package installed"
  [doctor.plugin]="plugin enabled"
  [doctor.loaded]="script loaded"
  [doctor.gesture_ok]="gesture %s: no conflicts"
  [doctor.gesture_conflict]="gesture %s: %s"
  [doctor.log]="Recent log messages:"

  [list.head.gestures]="ID|ON|FINGERS|AXIS|DEVICE|SOURCE|VIEW"
  [list.section.general]="General"
  [list.section.appearance]="Appearance"
  [list.section.behavior]="Behaviour"
  [list.section.gesture]="Gesture %s"

  [value.on]="on"
  [value.off]="off"
  [value.auto]="auto"
  [value.highlight]="accent colour"

  [choice.auto]="automatic"
  [choice.de]="Deutsch"
  [choice.en]="English"
  [choice.center]="centre"
  [choice.top]="top"
  [choice.bottom]="bottom"
  [choice.active]="active screen"
  [choice.primary]="primary screen"
  [choice.horizontal]="horizontal"
  [choice.vertical]="vertical"
  [choice.touchpad]="touchpad"
  [choice.touchscreen]="touchscreen"
  [choice.windows]="windows"
  [choice.activities]="activities"
  [choice.desktop]="current desktop"
  [choice.all]="all desktops"
  [choice.iconcarousel]="icon carousel"
  [choice.largeicons]="large icons"
  [choice.thumbnailgrid]="thumbnail grid"
  [choice.coverswitch]="cover switch"
  [choice.flipswitch]="flip switch"

  [desc.iconcarousel]="Icons on a reel, the centre one enlarged with a glow (as in v0.5)."
  [desc.largeicons]="Grid of large icons with a frame around the selection."
  [desc.thumbnailgrid]="Grid of live window previews."
  [desc.coverswitch]="Previews in a row, the side ones turned away in perspective."
  [desc.flipswitch]="Previews stacked at an angle; the gesture flips through the stack."
  [desc.windows]="Windows like Alt+Tab, most recently used first."
  [desc.activities]="KDE activities; releasing switches the activity."

  [setting.Language.label]="Language"
  [setting.Language.short]="Language of the command line and the menu."
  [setting.Language.detail]="auto follows LC_ALL, LC_MESSAGES and LANG; anything other than German shows English."
  [setting.IconSize.label]="Icon size"
  [setting.IconSize.short]="Base size of the icons; 0 = automatic."
  [setting.IconSize.detail]="Automatic is 6.5 %% of the screen height, limited to 56–88 px. Values below 16 count as 16."
  [setting.FocusScale.label]="Selection zoom"
  [setting.FocusScale.short]="How much the selected item is enlarged."
  [setting.FocusScale.detail]="100 %% = no zoom."
  [setting.Spacing.label]="Spacing"
  [setting.Spacing.short]="Distance between items, relative to the icon size."
  [setting.VisibleItems.label]="Visible items"
  [setting.VisibleItems.short]="Up to this count every item appears once; beyond it the reel scrolls endlessly."
  [setting.GlowEnabled.label]="Glow"
  [setting.GlowEnabled.short]="Glow behind the selected item."
  [setting.GlowStrength.label]="Glow strength"
  [setting.GlowStrength.short]="Opacity of the glow."
  [setting.GlowStrength.detail]="0 = no glow, 100 = as in version 0.5. For a larger glow raise GlowSize."
  [setting.GlowSize.label]="Glow size"
  [setting.GlowSize.short]="Diameter of the glow, relative to the icon size."
  [setting.GlowColor.label]="Glow colour"
  [setting.GlowColor.short]="highlight = accent colour of the colour scheme, or #RRGGBB."
  [setting.BackgroundOpacity.label]="Background opacity"
  [setting.BackgroundOpacity.short]="Opacity of the overlay background."
  [setting.CornerRadius.label]="Corner radius"
  [setting.CornerRadius.short]="Rounding of the overlay corners."
  [setting.ShowCaption.label]="Show title"
  [setting.ShowCaption.short]="Title of the selected window or name of the activity."
  [setting.FadeDuration.label]="Fade time"
  [setting.FadeDuration.short]="Duration of fading in and out."
  [setting.Placement.label]="Placement"
  [setting.Placement.short]="Vertical position of the overlay."
  [setting.Screen.label]="Screen"
  [setting.Screen.short]="Screen that shows the overlay."
  [setting.Detent.label]="Detent"
  [setting.Detent.short]="How strongly the list snaps to each item; 0 = even movement."
  [setting.EdgeScroll.label]="Scroll at the edge"
  [setting.EdgeScroll.short]="Keep scrolling while the fingers rest at the end of the swipe."
  [setting.EdgeScroll.detail]="KWin reports only a limited swipe distance. At its end the list keeps moving; move the fingers back a little to stop."
  [setting.EdgeDelay.label]="Edge delay"
  [setting.EdgeDelay.short]="Wait at the edge before the list moves on."
  [setting.EdgeSpeedMin.label]="Edge speed start"
  [setting.EdgeSpeedMin.short]="Starting speed at the edge in tenths of an item per second (25 = 2.5/s)."
  [setting.EdgeSpeedMax.label]="Edge speed end"
  [setting.EdgeSpeedMax.short]="Final speed at the edge in tenths of an item per second; at least the start speed."
  [setting.EdgeRamp.label]="Edge acceleration"
  [setting.EdgeRamp.short]="Time from start to final speed."
  [setting.Timeout.label]="Safety timeout"
  [setting.Timeout.short]="Closes the overlay if KWin reports no swipe events for this long."
  [setting.StartThreshold.label]="Start threshold"
  [setting.StartThreshold.short]="Minimum travel before the overlay appears."
  [setting.*.Enabled.label]="Enabled"
  [setting.*.Enabled.short]="Gesture is active."
  [setting.*.Fingers.label]="Fingers"
  [setting.*.Fingers.short]="Number of fingers."
  [setting.*.Axis.label]="Direction"
  [setting.*.Axis.short]="Swipe axis; a gesture always uses both directions of it."
  [setting.*.Device.label]="Device"
  [setting.*.Device.short]="Input device."
  [setting.*.Source.label]="Source"
  [setting.*.Source.short]="What is switched: windows or activities."
  [setting.*.View.label]="View"
  [setting.*.View.short]="How the items are shown."
  [setting.*.View.detail]="iconcarousel, largeicons, thumbnailgrid, coverswitch, flipswitch (see list views)."
  [setting.*.Sensitivity.label]="Sensitivity"
  [setting.*.Sensitivity.short]="Speed factor: 1.5 = faster, 0.7 = slower."
  [setting.*.AutoSensitivity.label]="Automatic speed"
  [setting.*.AutoSensitivity.short]="Speed adapts to the item count so every item is reachable in one swipe."
  [setting.*.Invert.label]="Invert"
  [setting.*.Invert.short]="Reverse the swipe direction."
  [setting.*.Wrap.label]="Wrap around"
  [setting.*.Wrap.short]="Continue from the start after the last item."
  [setting.*.Scope.label]="Windows from"
  [setting.*.Scope.short]="Windows source only: current desktop or all desktops."

  [tui.title.main]="%s %s"
  [tui.title.gestures]="Gestures"
  [tui.title.gesture]="Gesture %s"
  [tui.title.appearance]="Appearance"
  [tui.title.behavior]="Behaviour"
  [tui.title.general]="Language"
  [tui.title.status]="Status & diagnostics"
  [tui.title.output]="Output"
  [tui.title.help]="Help"
  [tui.keys.menu]="↑↓ select  ⏎ open  q quit"
  [tui.keys.list]="↑↓ select  ⏎ edit  space on/off  d delete  q back"
  [tui.keys.settings]="←→ change  ⏎ edit  r default  ? help  q back"
  [tui.keys.text]="↑↓ scroll  any other key: back"
  [tui.menu.gestures]="Gestures"
  [tui.menu.gestures.hint]="Create, edit, enable and disable swipe gestures."
  [tui.menu.appearance]="Appearance"
  [tui.menu.appearance.hint]="Icon size, glow, background, caption, placement."
  [tui.menu.behavior]="Behaviour"
  [tui.menu.behavior.hint]="Detent, scrolling at the edge, timeouts."
  [tui.menu.general]="Language"
  [tui.menu.general.hint]="Language of command line and menu."
  [tui.menu.status]="Status & diagnostics"
  [tui.menu.status.hint]="Checks the environment and gesture conflicts."
  [tui.menu.install]="Install / update"
  [tui.menu.install.hint]="Installs or updates the KWin script."
  [tui.menu.uninstall]="Uninstall"
  [tui.menu.uninstall.hint]="Removes the KWin script; settings are kept."
  [tui.menu.quit]="Quit"
  [tui.menu.quit.hint]="Leave the menu."
  [tui.gestures.count]="%s active"
  [tui.gestures.new]="+ New gesture …"
  [tui.gestures.new.hint]="Creates a gesture with the first free finger/axis combination."
  [tui.prompt.gesture_id]="Name of the new gesture"
  [tui.confirm.remove]="Remove gesture '%s'? (y/N)"
  [tui.confirm.uninstall]="Really uninstall? (y/N)"
  [tui.status.applied]="Applied."
  [tui.status.saved]="Saved; takes effect after install."
  [tui.status.apply_failed]="KWin did not reload the script (see Status & diagnostics)."
)

MSG_DE=(
  [help.usage]="%s %s – Touchpad-Wischgesten für KDE Plasma 6\n%s · %s\n\nAufruf:  %s [OPTIONEN] [BEFEHL] [ARGUMENTE]\nOhne Befehl öffnet sich das Menü.\n\nBefehle:\n  install            installieren oder aktualisieren\n  uninstall          entfernen (--purge: auch Einstellungen)\n  status             Zustand anzeigen\n  doctor             Umgebung und Gestenkonflikte prüfen\n  list WAS           settings | gestures | views | sources\n  get KEY            Wert anzeigen\n  set KEY WERT       Wert setzen (wird geprüft)\n  reset KEY|--all    auf Standard zurücksetzen\n  gesture …          Gesten verwalten (help gesture)\n  help THEMA         Details zu einem Befehl oder einer Einstellung\n\nOptionen:\n  --lang de|en       Sprache (Standard: Systemsprache, sonst Englisch)\n  --no-color         keine Farben\n  -h, --help         diese Hilfe\n  -V, --version      Version\n\nBeispiele:\n  %s set GlowStrength 60\n  %s set windows.View coverswitch\n  %s gesture disable activities\n  %s help GlowSize\n"
  [help.cmd.install]="install | update\n  Installiert das KWin-Skript oder aktualisiert es, übernimmt Einstellungen von v0.5,\n  legt die voreingestellten Gesten an und lädt das Skript.\n"
  [help.cmd.uninstall]="uninstall [--purge]\n  Deaktiviert und entfernt das KWin-Skript. --purge löscht auch alle Einstellungen.\n"
  [help.cmd.status]="status\n  Zeigt, ob das Skript installiert, aktiviert und geladen ist, und listet die Gesten.\n"
  [help.cmd.doctor]="doctor\n  Prüft Benutzer, Bash, benötigte Programme, Wayland, KWin und Konflikte mit\n  KWins eingebauten Gesten und zeigt die letzten Logmeldungen.\n"
  [help.cmd.list]="list settings | gestures | views | sources\n  Listet Einstellungen mit aktuellem Wert, Gesten, Darstellungen oder Quellen.\n"
  [help.cmd.get]="get KEY\n  Zeigt den aktuellen Wert. Gesten-Schlüssel: <geste>.<Feld>, z. B. windows.Fingers.\n"
  [help.cmd.set]="set KEY WERT\n  Prüft und speichert einen Wert und lädt das Skript neu.\n  Beispiel: set windows.Sensitivity 1.5\n"
  [help.cmd.reset]="reset KEY | --all\n  Setzt einen Schlüssel auf den Standard zurück, oder alle Einstellungen und Gesten.\n"
  [help.cmd.gesture]="gesture add ID [--fingers N] [--axis A] [--device D] [--source S] [--view V]\ngesture remove | enable | disable | show ID\n  Verwaltet Gesten. Ohne --fingers/--axis wählt add die erste freie Kombination.\n  Eine ID hat 1–24 Zeichen: a–z, 0–9 und '-', beginnend mit einem Buchstaben.\n"
  [help.cmd.help]="help [BEFEHL|KEY]\n  Zeigt die Übersicht oder Details zu einem Befehl oder einer Einstellung.\n"
  [help.setting.head]="%s  (%s, Standard %s)\n"
  [help.setting.range]="  Bereich: %s\n"
  [help.setting.current]="  Aktuell: %s\n"
  [help.setting.example]="  Beispiel: %s set %s %s\n"
  [help.gesture_key]="  Pro Geste: <geste>.%s, z. B. windows.%s\n"

  [err.unknown_command]="Unbekannter Befehl: %s (siehe --help)"
  [err.unknown_option]="Unbekannte Option: %s"
  [err.unknown_key]="Unbekannte Einstellung: %s (siehe list settings)"
  [err.unknown_topic]="Keine Hilfe zu: %s"
  [err.unknown_gesture]="Unbekannte Geste: %s"
  [err.invalid_value]="Ungültiger Wert für %s: '%s' – erwartet %s"
  [err.missing_args]="Argumente fehlen (siehe help %s)"
  [err.root]="Bitte als normaler Benutzer ausführen, nicht als root oder mit sudo."
  [err.bash]="Bash 5 oder neuer wird benötigt."
  [err.missing_command]="Benötigtes Programm fehlt: %s"
  [err.no_tty]="Das Menü braucht ein Terminal. Siehe --help."
  [err.gesture_id]="Ungültige Gesten-ID '%s': 1–24 Zeichen a–z, 0–9, '-', beginnend mit einem Buchstaben"
  [err.gesture_exists]="Geste gibt es schon: %s"
  [err.gesture_duplicate]="%s hätte dieselben Finger, Achse und Gerät wie Geste '%s'"
  [err.no_free_combination]="Keine freie Kombination aus Fingern und Achse mehr für %s"
  [err.unsafe_path]="%s wird nicht gelöscht: kein Verzeichnis, das dir gehört"
  [err.lang]="Unbekannte Sprache: %s (de oder en)"

  [info.installed]="Installiert nach: %s"
  [info.loaded]="Skript läuft."
  [info.not_loaded]="KWin hat das Skript nicht geladen. Fehler anzeigen mit: journalctl --user -b | grep -i %s"
  [info.kwin_unreachable]="KWin ist nicht erreichbar; das Skript wird bei der nächsten Anmeldung geladen."
  [info.relogin_once]="In dieser Sitzung läuft noch Version 0.5. Bitte einmal ab- und wieder anmelden."
  [info.legacy_removed]="Alte Version '%s' entfernt."
  [info.migrated]="Einstellungen von Version 0.5 übernommen."
  [info.removed]="Entfernt."
  [info.purged]="Einstellungen gelöscht."
  [info.saved]="%s = %s"
  [info.saved_not_installed]="Gespeichert. Wirkt nach der Installation."
  [info.gesture_added]="Geste '%s' angelegt: %s"
  [info.gesture_removed]="Geste '%s' entfernt."
  [info.reset_all]="Alle Einstellungen zurückgesetzt."

  [warn.not_wayland]="Keine Wayland-Sitzung: KWin bekommt Touchpadgesten nur unter Wayland."
  [conflict.desktops]="KWin wechselt mit dieser Geste auch die Arbeitsfläche (mehr als eine Fläche in dieser Richtung)."
  [conflict.overview]="KWin öffnet mit dieser Geste auch die Übersicht bzw. das Arbeitsflächenraster."

  [status.package]="Paket"
  [status.plugin]="Plugin"
  [status.kwin]="KWin"
  [status.gestures]="Gesten"
  [status.installed]="installiert (%s)"
  [status.not_installed]="nicht installiert"
  [status.enabled]="aktiviert"
  [status.disabled]="deaktiviert"
  [status.loaded]="geladen"
  [status.not_loaded]="nicht geladen"
  [status.unreachable]="nicht erreichbar"
  [status.none]="keine"

  [doctor.user]="normaler Benutzer"
  [doctor.bash]="Bash %s"
  [doctor.command]="Programm %s"
  [doctor.wayland]="Wayland-Sitzung"
  [doctor.kwin]="KWin über D-Bus erreichbar"
  [doctor.package]="Paket installiert"
  [doctor.plugin]="Plugin aktiviert"
  [doctor.loaded]="Skript geladen"
  [doctor.gesture_ok]="Geste %s: keine Konflikte"
  [doctor.gesture_conflict]="Geste %s: %s"
  [doctor.log]="Letzte Logmeldungen:"

  [list.head.gestures]="ID|AN|FINGER|ACHSE|GERÄT|QUELLE|DARSTELLUNG"
  [list.section.general]="Allgemein"
  [list.section.appearance]="Darstellung"
  [list.section.behavior]="Verhalten"
  [list.section.gesture]="Geste %s"

  [value.on]="an"
  [value.off]="aus"
  [value.auto]="auto"
  [value.highlight]="Akzentfarbe"

  [choice.auto]="automatisch"
  [choice.de]="Deutsch"
  [choice.en]="English"
  [choice.center]="Mitte"
  [choice.top]="oben"
  [choice.bottom]="unten"
  [choice.active]="aktiver Bildschirm"
  [choice.primary]="primärer Bildschirm"
  [choice.horizontal]="waagerecht"
  [choice.vertical]="senkrecht"
  [choice.touchpad]="Touchpad"
  [choice.touchscreen]="Touchscreen"
  [choice.windows]="Fenster"
  [choice.activities]="Aktivitäten"
  [choice.desktop]="aktuelle Arbeitsfläche"
  [choice.all]="alle Arbeitsflächen"
  [choice.iconcarousel]="Icon-Karussell"
  [choice.largeicons]="Große Icons"
  [choice.thumbnailgrid]="Vorschau-Raster"
  [choice.coverswitch]="Cover Switch"
  [choice.flipswitch]="Flip Switch"

  [desc.iconcarousel]="Icons in einem Band, das mittlere vergrößert mit Glow (wie v0.5)."
  [desc.largeicons]="Raster großer Icons mit Rahmen um die Auswahl."
  [desc.thumbnailgrid]="Raster mit Live-Vorschaubildern der Fenster."
  [desc.coverswitch]="Vorschaubilder in einer Reihe, die seitlichen perspektivisch gedreht."
  [desc.flipswitch]="Vorschaubilder schräg gestapelt; die Geste blättert durch den Stapel."
  [desc.windows]="Fenster wie Alt+Tab, zuletzt benutzte zuerst."
  [desc.activities]="KDE-Aktivitäten; loslassen wechselt die Aktivität."

  [setting.Language.label]="Sprache"
  [setting.Language.short]="Sprache von Kommandozeile und Menü."
  [setting.Language.detail]="auto richtet sich nach LC_ALL, LC_MESSAGES und LANG; alles außer Deutsch zeigt Englisch."
  [setting.IconSize.label]="Icongröße"
  [setting.IconSize.short]="Grundgröße der Icons; 0 = automatisch."
  [setting.IconSize.detail]="Automatisch sind 6,5 %% der Bildschirmhöhe, begrenzt auf 56–88 px. Werte unter 16 gelten als 16."
  [setting.FocusScale.label]="Vergrößerung Auswahl"
  [setting.FocusScale.short]="Wie stark das ausgewählte Element vergrößert wird."
  [setting.FocusScale.detail]="100 %% = keine Vergrößerung."
  [setting.Spacing.label]="Abstand"
  [setting.Spacing.short]="Abstand der Elemente, bezogen auf die Icongröße."
  [setting.VisibleItems.label]="Sichtbare Elemente"
  [setting.VisibleItems.short]="Bis zu dieser Anzahl erscheint jedes Element einmal; darüber läuft das Band endlos."
  [setting.GlowEnabled.label]="Glow"
  [setting.GlowEnabled.short]="Leuchten hinter dem ausgewählten Element."
  [setting.GlowStrength.label]="Glow-Stärke"
  [setting.GlowStrength.short]="Deckkraft des Glows."
  [setting.GlowStrength.detail]="0 = kein Glow, 100 = wie in Version 0.5. Für einen größeren Glow GlowSize erhöhen."
  [setting.GlowSize.label]="Glow-Größe"
  [setting.GlowSize.short]="Durchmesser des Glows, bezogen auf die Icongröße."
  [setting.GlowColor.label]="Glow-Farbe"
  [setting.GlowColor.short]="highlight = Akzentfarbe des Farbschemas, oder #RRGGBB."
  [setting.BackgroundOpacity.label]="Hintergrund-Deckkraft"
  [setting.BackgroundOpacity.short]="Deckkraft des Overlay-Hintergrunds."
  [setting.CornerRadius.label]="Eckenradius"
  [setting.CornerRadius.short]="Rundung der Overlay-Ecken."
  [setting.ShowCaption.label]="Titel anzeigen"
  [setting.ShowCaption.short]="Titel des ausgewählten Fensters bzw. Name der Aktivität."
  [setting.FadeDuration.label]="Blendzeit"
  [setting.FadeDuration.short]="Dauer des Ein- und Ausblendens."
  [setting.Placement.label]="Lage"
  [setting.Placement.short]="Senkrechte Position des Overlays."
  [setting.Screen.label]="Bildschirm"
  [setting.Screen.short]="Bildschirm, auf dem das Overlay erscheint."
  [setting.Detent.label]="Einrasten"
  [setting.Detent.short]="Wie stark die Liste an jedem Element einrastet; 0 = gleichmäßig."
  [setting.EdgeScroll.label]="Am Rand weiterlaufen"
  [setting.EdgeScroll.short]="Liste läuft weiter, solange die Finger am Ende der Wischstrecke liegen."
  [setting.EdgeScroll.detail]="KWin meldet nur eine begrenzte Wischstrecke. An ihrem Ende läuft die Liste weiter; Finger etwas zurück hält sie an."
  [setting.EdgeDelay.label]="Wartezeit am Rand"
  [setting.EdgeDelay.short]="Wartezeit am Rand, bevor die Liste weiterläuft."
  [setting.EdgeSpeedMin.label]="Randtempo Anfang"
  [setting.EdgeSpeedMin.short]="Anfangstempo am Rand in Zehntel Elementen pro Sekunde (25 = 2,5/s)."
  [setting.EdgeSpeedMax.label]="Randtempo Ende"
  [setting.EdgeSpeedMax.short]="Endtempo am Rand in Zehntel Elementen pro Sekunde; mindestens das Anfangstempo."
  [setting.EdgeRamp.label]="Randbeschleunigung"
  [setting.EdgeRamp.short]="Zeit vom Anfangs- zum Endtempo."
  [setting.Timeout.label]="Sicherheitsabbruch"
  [setting.Timeout.short]="Schließt das Overlay, wenn KWin so lange keine Wischereignisse meldet."
  [setting.StartThreshold.label]="Startschwelle"
  [setting.StartThreshold.short]="Mindestweg, bevor das Overlay erscheint."
  [setting.*.Enabled.label]="Aktiv"
  [setting.*.Enabled.short]="Geste ist eingeschaltet."
  [setting.*.Fingers.label]="Finger"
  [setting.*.Fingers.short]="Anzahl der Finger."
  [setting.*.Axis.label]="Richtung"
  [setting.*.Axis.short]="Wischachse; eine Geste belegt immer beide Richtungen."
  [setting.*.Device.label]="Gerät"
  [setting.*.Device.short]="Eingabegerät."
  [setting.*.Source.label]="Quelle"
  [setting.*.Source.short]="Was gewechselt wird: Fenster oder Aktivitäten."
  [setting.*.View.label]="Darstellung"
  [setting.*.View.short]="Wie die Elemente angezeigt werden."
  [setting.*.View.detail]="iconcarousel, largeicons, thumbnailgrid, coverswitch, flipswitch (siehe list views)."
  [setting.*.Sensitivity.label]="Tempo"
  [setting.*.Sensitivity.short]="Tempo-Faktor: 1.5 = schneller, 0.7 = langsamer."
  [setting.*.AutoSensitivity.label]="Automatisches Tempo"
  [setting.*.AutoSensitivity.short]="Tempo passt sich der Anzahl an, sodass jedes Element in einer Wischstrecke erreichbar ist."
  [setting.*.Invert.label]="Umkehren"
  [setting.*.Invert.short]="Wischrichtung umkehren."
  [setting.*.Wrap.label]="Endlos"
  [setting.*.Wrap.short]="Nach dem letzten Element wieder vorn beginnen."
  [setting.*.Scope.label]="Fenster von"
  [setting.*.Scope.short]="Nur Quelle Fenster: aktuelle Arbeitsfläche oder alle."

  [tui.title.gestures]="Gesten"
  [tui.title.gesture]="Geste %s"
  [tui.title.appearance]="Darstellung"
  [tui.title.behavior]="Verhalten"
  [tui.title.general]="Sprache"
  [tui.title.status]="Status & Diagnose"
  [tui.title.output]="Ausgabe"
  [tui.title.help]="Hilfe"
  [tui.keys.menu]="↑↓ wählen  ⏎ öffnen  q beenden"
  [tui.keys.list]="↑↓ wählen  ⏎ bearbeiten  Leertaste an/aus  d löschen  q zurück"
  [tui.keys.settings]="←→ ändern  ⏎ eingeben  r Standard  ? Hilfe  q zurück"
  [tui.keys.text]="↑↓ blättern  andere Taste: zurück"
  [tui.menu.gestures]="Gesten"
  [tui.menu.gestures.hint]="Wischgesten anlegen, bearbeiten, an- und ausschalten."
  [tui.menu.appearance]="Darstellung"
  [tui.menu.appearance.hint]="Icongröße, Glow, Hintergrund, Titel, Lage."
  [tui.menu.behavior]="Verhalten"
  [tui.menu.behavior.hint]="Einrasten, Weiterlaufen am Rand, Zeitlimits."
  [tui.menu.general]="Sprache"
  [tui.menu.general.hint]="Sprache von Kommandozeile und Menü."
  [tui.menu.status]="Status & Diagnose"
  [tui.menu.status.hint]="Prüft die Umgebung und Gestenkonflikte."
  [tui.menu.install]="Installieren / Aktualisieren"
  [tui.menu.install.hint]="Installiert oder aktualisiert das KWin-Skript."
  [tui.menu.uninstall]="Deinstallieren"
  [tui.menu.uninstall.hint]="Entfernt das KWin-Skript; Einstellungen bleiben erhalten."
  [tui.menu.quit]="Beenden"
  [tui.menu.quit.hint]="Menü verlassen."
  [tui.gestures.count]="%s aktiv"
  [tui.gestures.new]="+ Neue Geste …"
  [tui.gestures.new.hint]="Legt eine Geste mit der ersten freien Kombination aus Fingern und Achse an."
  [tui.prompt.gesture_id]="Name der neuen Geste"
  [tui.confirm.remove]="Geste '%s' entfernen? (j/N)"
  [tui.confirm.uninstall]="Wirklich deinstallieren? (j/N)"
  [tui.status.applied]="Übernommen."
  [tui.status.saved]="Gespeichert; wirkt nach der Installation."
  [tui.status.apply_failed]="KWin hat das Skript nicht neu geladen (siehe Status & Diagnose)."
)

# Looks up a text in the active language, falls back to English, then to the key.
msg() {
  local key=$1 text
  shift
  if [[ $UI_LANG == de && -n ${MSG_DE[$key]+set} ]]; then
    text=${MSG_DE[$key]}
  elif [[ -n ${MSG_EN[$key]+set} ]]; then
    text=${MSG_EN[$key]}
  else
    text=$key
  fi
  # shellcheck disable=SC2059 # texts are our own format strings; arguments never are
  printf -- "$text" "$@"
}

msg_exists() { [[ -n ${MSG_EN[$1]+set} ]]; }

lang_resolve() {
  local requested=$1
  if [[ -z $requested || $requested == auto ]]; then
    requested=${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}
  fi
  if [[ $requested == de* ]]; then printf 'de'; else printf 'en'; fi
}

# ═══ 4 Terminal output ═══════════════════════════════════════════════════════

COLOR=false

# Column alignment counts characters; Bash only does that in a working UTF-8 locale
# (a configured but uninstalled locale silently falls back to bytes).
term_ensure_utf8() {
  local probe="é"
  if ((${#probe} != 1)); then export LC_ALL=C.UTF-8; fi
}

term_init_colors() {
  local disabled=$1
  if [[ -t 1 && -z ${NO_COLOR:-} && $disabled != true ]]; then COLOR=true; fi
}

style() {
  local code=$1
  shift
  if $COLOR; then printf '\e[%sm%s\e[0m' "$code" "$*"; else printf '%s' "$*"; fi
}

say() { printf '%s\n' "$*"; }
mark_ok() { printf '%s %s\n' "$(style 32 '✔')" "$*"; }
mark_warn() { printf '%s %s\n' "$(style 33 '!')" "$*"; }
mark_fail() { printf '%s %s\n' "$(style 31 '✘')" "$*"; }
report_error() { mark_fail "$*" >&2; }

die() {
  local code=$1
  shift
  report_error "$*"
  exit "$code"
}

# ═══ 5 Registry access ═══════════════════════════════════════════════════════

# Maps a concrete key (windows.Fingers) to its registry pattern (*.Fingers).
registry_pattern() {
  if [[ $1 == *.* ]]; then printf '*.%s' "${1#*.}"; else printf '%s' "$1"; fi
}

registry_entry() {
  local pattern entry
  pattern=$(registry_pattern "$1")
  for entry in "${SETTINGS[@]}"; do
    if [[ ${entry%%|*} == "$pattern" ]]; then
      printf '%s' "$entry"
      return 0
    fi
  done
  return 1
}

# registry_field KEY type|default|constraint|step|unit|section
registry_field() {
  local entry
  local -a fields
  entry=$(registry_entry "$1") || return 1
  IFS='|' read -r -a fields <<<"$entry|"
  case $2 in
    type) printf '%s' "${fields[1]}" ;;
    default) printf '%s' "${fields[2]}" ;;
    constraint) printf '%s' "${fields[3]}" ;;
    step) printf '%s' "${fields[4]}" ;;
    unit) printf '%s' "${fields[5]}" ;;
    section) printf '%s' "${fields[6]}" ;;
  esac
}

registry_keys() {
  local section=$1 entry
  for entry in "${SETTINGS[@]}"; do
    if [[ ${entry##*|} == "$section" ]]; then say "${entry%%|*}"; fi
  done
}

registry_choices() { registry_field "$1" constraint | tr ',' '\n'; }

preset_value() {
  local id=$1 field=$2 entry pair
  for entry in "${GESTURE_PRESETS[@]}"; do
    [[ ${entry%%|*} == "$id" ]] || continue
    for pair in ${entry#*|}; do
      if [[ ${pair%%=*} == "$field" ]]; then
        printf '%s' "${pair#*=}"
        return 0
      fi
    done
  done
  return 1
}

setting_default() {
  local key=$1
  if [[ $key == *.* ]] && preset_value "${key%%.*}" "${key#*.}"; then return 0; fi
  registry_field "$key" default
}

# Human-readable description of the allowed values, e.g. "0..100 %" or "true|false".
setting_expectation() {
  local key=$1 type constraint unit
  type=$(registry_field "$key" type)
  constraint=$(registry_field "$key" constraint)
  unit=$(registry_field "$key" unit)
  case $type in
    bool) printf 'true|false' ;;
    int | real) printf '%s%s' "${constraint/../–}" "${unit:+ $unit}" ;;
    enum) printf '%s' "${constraint//,/|}" ;;
    color) printf 'highlight|#RRGGBB' ;;
  esac
}

# ═══ 6 Validation ════════════════════════════════════════════════════════════

# Fixed-point thousandths so reals compare without bc: "1.5" → 1500.
to_milli() {
  local value=$1 whole fraction=""
  whole=${value%%.*}
  [[ $value == *.* ]] && fraction=${value#*.}
  fraction="${fraction}000"
  printf '%d' $((10#$whole * 1000 + 10#${fraction:0:3}))
}

in_range() {
  local value=$1 constraint=$2 scale=$3
  local low=${constraint%%..*} high=${constraint##*..}
  if [[ $scale == milli ]]; then
    value=$(to_milli "$value") low=$(to_milli "$low") high=$(to_milli "$high")
  fi
  ((10#$value >= 10#$low && 10#$value <= 10#$high))
}

value_valid() {
  local key=$1 value=$2 type constraint
  type=$(registry_field "$key" type)
  constraint=$(registry_field "$key" constraint)
  case $type in
    bool) [[ $value == true || $value == false ]] ;;
    int) [[ $value =~ ^[0-9]{1,6}$ ]] && in_range "$value" "$constraint" plain ;;
    real) [[ $value =~ ^[0-9]{1,3}(\.[0-9]{1,3})?$ ]] && in_range "$value" "$constraint" milli ;;
    enum) [[ ",$constraint," == *",$value,"* ]] ;;
    color) [[ $value == highlight || $value =~ ^#[0-9A-Fa-f]{6}$ ]] ;;
    *) return 1 ;;
  esac
}

gesture_id_valid() { [[ $1 =~ $GESTURE_ID_PATTERN ]]; }

# Known keys: registry globals, and <existing-gesture>.<Field>.
key_known() {
  local key=$1
  registry_entry "$key" >/dev/null || return 1
  if [[ $key == *.* ]]; then gesture_exists "${key%%.*}"; else [[ $key != \** ]]; fi
}

# ═══ 7 Configuration (kwinrc) ════════════════════════════════════════════════

cfg_read() {
  kreadconfig6 --file "$CONFIG_FILE" --group "$CONFIG_GROUP" --key "$1" --default "$2"
}

cfg_write() {
  kwriteconfig6 --file "$CONFIG_FILE" --group "$CONFIG_GROUP" --key "$1" "$2"
}

cfg_delete() {
  kwriteconfig6 --file "$CONFIG_FILE" --group "$CONFIG_GROUP" --key "$1" --delete
}

cfg_is_set() { [[ $(cfg_read "$1" "$UNSET_MARKER") != "$UNSET_MARKER" ]]; }

# Current value; an invalid stored value reads as the default, as in the QML.
cfg_get() {
  local key=$1 value default
  default=$(setting_default "$key")
  value=$(cfg_read "$key" "$default")
  if value_valid "$key" "$value"; then printf '%s' "$value"; else printf '%s' "$default"; fi
}

# Validates and stores; prints the reason and returns EXIT_USAGE on rejection.
cfg_set() {
  local key=$1 value=$2
  if ! key_known "$key"; then
    report_error "$(msg err.unknown_key "$key")"
    return "$EXIT_USAGE"
  fi
  [[ $(registry_field "$key" type) == bool ]] && value=${value,,}
  if ! value_valid "$key" "$value"; then
    report_error "$(msg err.invalid_value "$key" "$value" "$(setting_expectation "$key")")"
    return "$EXIT_USAGE"
  fi
  if [[ $key == *.* ]]; then gesture_check_change "${key%%.*}" "${key#*.}" "$value" || return; fi
  cfg_write "$key" "$value"
}

cfg_reset() { cfg_set "$1" "$(setting_default "$1")"; }

# v0.5 kept three keys without gesture prefix; they belong to the windows gesture now.
cfg_migrate() {
  local key value migrated=false
  cfg_is_set ConfigVersion && return 0
  for key in "${LEGACY_KEYS[@]}"; do
    cfg_is_set "$key" || continue
    value=$(cfg_read "$key" "")
    if value_valid "windows.$key" "$value"; then cfg_write "windows.$key" "$value"; fi
    cfg_delete "$key"
    migrated=true
  done
  cfg_write ConfigVersion "$CONFIG_VERSION"
  if $migrated; then say "$(msg info.migrated)"; fi
}

cfg_purge() {
  local key id field
  for id in $(gesture_ids); do
    for field in "${GESTURE_FIELDS[@]}"; do cfg_delete "$id.$field"; done
  done
  for key in "${INTERNAL_KEYS[@]}" "${LEGACY_KEYS[@]}"; do cfg_delete "$key"; done
  for key in $(registry_keys general) $(registry_keys appearance) $(registry_keys behavior); do
    cfg_delete "$key"
  done
  kwriteconfig6 --file "$CONFIG_FILE" --group Plugins --key "${PLUGIN_ID}Enabled" --delete
}

# ═══ 8 Gestures ══════════════════════════════════════════════════════════════

gesture_ids() {
  local id list
  list=$(cfg_read Gestures "$DEFAULT_GESTURES")
  for id in ${list//,/ }; do
    if gesture_id_valid "$id"; then say "$id"; fi
  done
}

gesture_exists() {
  local id
  for id in $(gesture_ids); do
    if [[ $id == "$1" ]]; then return 0; fi
  done
  return 1
}

gesture_require() {
  gesture_exists "$1" && return 0
  report_error "$(msg err.unknown_gesture "$1")"
  return "$EXIT_USAGE"
}

gesture_field() { cfg_get "$1.$2"; }

gesture_signature() {
  printf '%s/%s/%s' "$(gesture_field "$1" Fingers)" "$(gesture_field "$1" Axis)" "$(gesture_field "$1" Device)"
}

gesture_enabled() { [[ $(gesture_field "$1" Enabled) == true ]]; }

# Prints the id of another enabled gesture that already uses SIGNATURE.
gesture_owner_of() {
  local signature=$1 except=$2 id
  for id in $(gesture_ids); do
    [[ $id == "$except" ]] && continue
    if gesture_enabled "$id" && [[ $(gesture_signature "$id") == "$signature" ]]; then
      say "$id"
      return 0
    fi
  done
  return 1
}

# Rejects a field change that would make two enabled gestures share fingers/axis/device.
gesture_check_change() {
  local id=$1 field=$2 value=$3 fingers axis device enabled owner
  fingers=$(gesture_field "$id" Fingers)
  axis=$(gesture_field "$id" Axis)
  device=$(gesture_field "$id" Device)
  enabled=$(gesture_field "$id" Enabled)
  case $field in
    Fingers) fingers=$value ;;
    Axis) axis=$value ;;
    Device) device=$value ;;
    Enabled) enabled=$value ;;
    *) return 0 ;;
  esac
  [[ $enabled == true ]] || return 0
  if owner=$(gesture_owner_of "$fingers/$axis/$device" "$id"); then
    report_error "$(msg err.gesture_duplicate "$id" "$owner")"
    return "$EXIT_USAGE"
  fi
}

gesture_free_combination() {
  local device=$1 fingers axis
  for fingers in 3 4 5; do
    for axis in horizontal vertical; do
      if ! gesture_owner_of "$fingers/$axis/$device" "" >/dev/null; then
        say "$fingers $axis"
        return 0
      fi
    done
  done
  return 1
}

gesture_write_list() {
  local IFS=,
  cfg_write Gestures "$*"
}

# gesture_add ID [Field=value …]; missing fields get preset or registry defaults.
gesture_add() {
  local id=$1 pair field value
  shift
  local -A values=()
  if ! gesture_id_valid "$id"; then report_error "$(msg err.gesture_id "$id")"; return "$EXIT_USAGE"; fi
  if gesture_exists "$id"; then report_error "$(msg err.gesture_exists "$id")"; return "$EXIT_USAGE"; fi
  for field in "${GESTURE_FIELDS[@]}"; do values[$field]=$(setting_default "$id.$field"); done
  for pair in "$@"; do values[${pair%%=*}]=${pair#*=}; done
  for field in "${GESTURE_FIELDS[@]}"; do
    value=${values[$field]}
    if ! value_valid "*.$field" "$value"; then
      report_error "$(msg err.invalid_value "$field" "$value" "$(setting_expectation "*.$field")")"
      return "$EXIT_USAGE"
    fi
  done
  local owner
  local -a ids
  if owner=$(gesture_owner_of "${values[Fingers]}/${values[Axis]}/${values[Device]}" "$id"); then
    report_error "$(msg err.gesture_duplicate "$id" "$owner")"
    return "$EXIT_USAGE"
  fi
  for field in "${GESTURE_FIELDS[@]}"; do cfg_write "$id.$field" "${values[$field]}"; done
  mapfile -t ids < <(gesture_ids)
  gesture_write_list "${ids[@]}" "$id"
}

gesture_remove() {
  local id=$1 field other
  local -a keep=()
  gesture_require "$id" || return
  for field in "${GESTURE_FIELDS[@]}"; do cfg_delete "$id.$field"; done
  for other in $(gesture_ids); do
    if [[ $other != "$id" ]]; then keep+=("$other"); fi
  done
  gesture_write_list "${keep[@]}"
}

# Creates the preset gestures on first install, keeping values migrated from v0.5.
gestures_init() {
  local id field
  cfg_is_set Gestures && return 0
  for id in ${DEFAULT_GESTURES//,/ }; do
    for field in "${GESTURE_FIELDS[@]}"; do
      cfg_is_set "$id.$field" || cfg_write "$id.$field" "$(setting_default "$id.$field")"
    done
  done
  cfg_write Gestures "$DEFAULT_GESTURES"
}

gesture_summary() {
  local id=$1 arrow="↔"
  [[ $(gesture_field "$id" Axis) == vertical ]] && arrow="↕"
  printf '%s %s · %s · %s' "$(gesture_field "$id" Fingers)" "$arrow" \
    "$(msg "choice.$(gesture_field "$id" Source)")" "$(msg "choice.$(gesture_field "$id" View)")"
}

# Message keys of KWin's built-in gestures that fire together with this one.
gesture_builtin_conflicts() {
  local id=$1 fingers axis device columns rows
  fingers=$(gesture_field "$id" Fingers)
  axis=$(gesture_field "$id" Axis)
  device=$(gesture_field "$id" Device)
  read -r columns rows < <(kwin_desktop_grid)
  if [[ $device == touchpad ]]; then
    if [[ $axis == horizontal && $fingers =~ ^[34]$ ]] && ((columns > 1)); then say conflict.desktops; fi
    if [[ $axis == vertical && $fingers == 3 ]] && ((rows > 1)); then say conflict.desktops; fi
    if [[ $axis == vertical && $fingers == 4 ]]; then say conflict.overview; fi
  else
    if [[ $axis == horizontal && $fingers == 3 ]] && ((columns > 1)); then say conflict.desktops; fi
    if [[ $axis == vertical && $fingers == 3 ]]; then say conflict.overview; fi
  fi
  return 0
}

# ═══ 9 KWin (D-Bus) ══════════════════════════════════════════════════════════

kwin_call() { busctl --user call org.kde.KWin "$@"; }

kwin_reachable() {
  kwin_call /Scripting org.kde.kwin.Scripting isScriptLoaded s "$PLUGIN_ID" >/dev/null 2>&1
}

kwin_script_loaded() {
  local reply
  reply=$(kwin_call /Scripting org.kde.kwin.Scripting isScriptLoaded s "$1" 2>/dev/null) || return 1
  [[ $reply == "b true" ]]
}

# Unloading a script that is not loaded is fine for every caller.
kwin_unload() {
  kwin_call /Scripting org.kde.kwin.Scripting unloadScript s "$1" >/dev/null 2>&1 || true
}

kwin_reconfigure() { kwin_call /KWin org.kde.KWin reconfigure >/dev/null 2>&1; }

kwin_plugin_set() {
  kwriteconfig6 --file "$CONFIG_FILE" --group Plugins --key "${1}Enabled" --type bool "$2"
}

kwin_plugin_enabled() {
  [[ $(kreadconfig6 --file "$CONFIG_FILE" --group Plugins --key "${PLUGIN_ID}Enabled" --default false) == true ]]
}

# reconfigure makes KWin load every enabled script that is not running.
kwin_reload() {
  kwin_unload "$PLUGIN_ID"
  kwin_reconfigure || return 1
  for _ in {1..20}; do
    kwin_script_loaded "$PLUGIN_ID" && return 0
    sleep 0.1
  done
  return 1
}

kwin_desktop_property() {
  busctl --user get-property org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager "$1" \
    2>/dev/null | awk '{print $2}'
}

# Prints "columns rows" of the virtual desktop grid (live, else from kwinrc).
kwin_desktop_grid() {
  local count rows
  count=$(kwin_desktop_property count || true)
  rows=$(kwin_desktop_property rows || true)
  [[ $count =~ ^[0-9]+$ ]] || count=$(kreadconfig6 --file "$CONFIG_FILE" --group Desktops --key Number --default 1)
  [[ $rows =~ ^[0-9]+$ ]] || rows=$(kreadconfig6 --file "$CONFIG_FILE" --group Desktops --key Rows --default 1)
  [[ $count =~ ^[0-9]+$ && $count -gt 0 ]] || count=1
  [[ $rows =~ ^[0-9]+$ && $rows -gt 0 ]] || rows=1
  ((rows > count)) && rows=$count
  printf '%d %d\n' $(((count + rows - 1) / rows)) "$rows"
}

# ═══ 10 Environment ══════════════════════════════════════════════════════════

readonly -a REQUIRED_COMMANDS=(busctl kreadconfig6 kwriteconfig6)

env_require_user() { ((EUID != 0)) || die "$EXIT_USAGE" "$(msg err.root)"; }

env_require_commands() {
  local command
  for command in "${REQUIRED_COMMANDS[@]}"; do
    command -v "$command" >/dev/null || die "$EXIT_RUNTIME" "$(msg err.missing_command "$command")"
  done
}

env_is_wayland() { [[ ${XDG_SESSION_TYPE:-} == wayland ]]; }

package_installed() { [[ -f $PACKAGE_DIR/metadata.json ]]; }

package_version() {
  sed -n '/"Version"/{s/.*"Version": *"\([^"]*\)".*/\1/p;q;}' "$PACKAGE_DIR/metadata.json" 2>/dev/null
}

# ═══ 11 Package ══════════════════════════════════════════════════════════════

CLEANUP_PATHS=()

safe_remove_dir() {
  local path=$1
  if [[ -L $path ]]; then
    rm -f -- "$path"
  elif [[ -e $path ]]; then
    [[ -d $path && -O $path ]] || die "$EXIT_RUNTIME" "$(msg err.unsafe_path "$path")"
    rm -rf -- "$path"
  fi
}

package_write_tree() {
  local root=$1 build_id=$2 entry path
  local build="$root/contents/ui/build-$build_id"
  mkdir -p "$build/views/parts" "$build/sources"
  qml_metadata >"$root/metadata.json"
  qml_entry >"$root/contents/ui/main.qml"
  qml_defaults_js >"$build/defaults.js"
  for entry in "${QML_FILES[@]}"; do
    path=${entry%%|*}
    "${entry#*|}" >"$build/$path"
  done
}

PACKAGE_BUILD_ID=""

# Builds next to the target and swaps it in, so KWin never sees half a package.
package_install() {
  local staging
  PACKAGE_BUILD_ID="${APP_VERSION}-$(date +%Y%m%d%H%M%S)"
  mkdir -p "$SCRIPTS_DIR"
  staging=$(mktemp -d "$SCRIPTS_DIR/.${PLUGIN_ID}.XXXXXX")
  CLEANUP_PATHS+=("$staging")
  chmod 755 "$staging"
  (umask 022 && package_write_tree "$staging" "$PACKAGE_BUILD_ID")
  safe_remove_dir "$PACKAGE_DIR"
  mv -- "$staging" "$PACKAGE_DIR"
}

legacy_remove() {
  local id
  for id in "${LEGACY_IDS[@]}"; do
    [[ -d $SCRIPTS_DIR/$id ]] || continue
    kwin_plugin_set "$id" false
    kwin_unload "$id"
    safe_remove_dir "$SCRIPTS_DIR/$id"
    say "$(msg info.legacy_removed "$id")"
  done
}

# Reloads the running script after a settings change, if there is one.
config_apply() {
  package_installed && kwin_plugin_enabled || return 2
  kwin_reachable || return 2
  kwin_reload
}

# ═══ 12 Commands ═════════════════════════════════════════════════════════════

cmd_version() { say "$APP_NAME $APP_VERSION · $APP_VENDOR · $APP_LICENSE"; }

cmd_install() {
  local v05_running=false
  env_require_commands
  env_is_wayland || mark_warn "$(msg warn.not_wayland)"
  if kwin_script_loaded "$PLUGIN_ID" && ! cfg_is_set BuildId; then v05_running=true; fi
  legacy_remove
  cfg_migrate
  gestures_init
  package_install
  cfg_write BuildId "$PACKAGE_BUILD_ID"
  kwin_plugin_set "$PLUGIN_ID" true
  say "$(msg info.installed "$PACKAGE_DIR")"
  if ! kwin_reachable; then
    mark_warn "$(msg info.kwin_unreachable)"
  elif kwin_reload; then
    mark_ok "$(msg info.loaded)"
  else
    mark_fail "$(msg info.not_loaded "$PLUGIN_ID")"
  fi
  if $v05_running; then mark_warn "$(msg info.relogin_once)"; fi
}

cmd_uninstall() {
  local purge=false
  case ${1:-} in
    --purge) purge=true ;;
    "") ;;
    *) die "$EXIT_USAGE" "$(msg err.unknown_option "$1")" ;;
  esac
  env_require_commands
  kwin_plugin_set "$PLUGIN_ID" false
  kwin_unload "$PLUGIN_ID"
  safe_remove_dir "$PACKAGE_DIR"
  kwin_reconfigure || true # KWin may not run (e.g. from a TTY); files are gone either way
  if $purge; then
    cfg_purge
    say "$(msg info.purged)"
  fi
  mark_ok "$(msg info.removed)"
}

status_line() { printf '  %s %s\n' "$(fit "$1" 10)" "$2"; }

cmd_status() {
  local kwin_state id gestures=""
  env_require_commands
  if package_installed; then
    status_line "$(msg status.package)" "$(msg status.installed "$(package_version)")"
  else
    status_line "$(msg status.package)" "$(msg status.not_installed)"
  fi
  if kwin_plugin_enabled; then
    status_line "$(msg status.plugin)" "$(msg status.enabled)"
  else
    status_line "$(msg status.plugin)" "$(msg status.disabled)"
  fi
  if ! kwin_reachable; then
    kwin_state=$(msg status.unreachable)
  elif kwin_script_loaded "$PLUGIN_ID"; then
    kwin_state=$(msg status.loaded)
  else
    kwin_state=$(msg status.not_loaded)
  fi
  status_line "$(msg status.kwin)" "$kwin_state"
  for id in $(gesture_ids); do
    if gesture_enabled "$id"; then gestures+="${gestures:+, }$id ($(gesture_summary "$id"))"; fi
  done
  status_line "$(msg status.gestures)" "${gestures:-$(msg status.none)}"
}

doctor_check() {
  local label=$1
  shift
  if "$@" >/dev/null 2>&1; then mark_ok "$label"; else mark_fail "$label"; fi
}

doctor_gestures() {
  local id conflict found
  for id in $(gesture_ids); do
    gesture_enabled "$id" || continue
    found=false
    for conflict in $(gesture_builtin_conflicts "$id"); do
      mark_warn "$(msg doctor.gesture_conflict "$id" "$(msg "$conflict")")"
      found=true
    done
    if ! $found; then mark_ok "$(msg doctor.gesture_ok "$id")"; fi
  done
}

doctor_log() {
  command -v journalctl >/dev/null || return 0
  local lines
  # Log lines may quote foreign text; drop control characters before printing them.
  lines=$(journalctl --user -b --no-pager -o cat 2>/dev/null | grep -i -- "$PLUGIN_ID" | tail -n 5 |
    tr -d '\000-\010\013-\037\177' || true)
  [[ -n $lines ]] || return 0
  say ""
  say "$(msg doctor.log)"
  say "$lines"
}

cmd_doctor() {
  local command
  doctor_check "$(msg doctor.user)" test "$EUID" -ne 0
  doctor_check "$(msg doctor.bash "$BASH_VERSION")" test "${BASH_VERSINFO[0]}" -ge 5
  for command in "${REQUIRED_COMMANDS[@]}"; do
    doctor_check "$(msg doctor.command "$command")" command -v "$command"
  done
  doctor_check "$(msg doctor.wayland)" env_is_wayland
  for command in "${REQUIRED_COMMANDS[@]}"; do command -v "$command" >/dev/null || return 0; done
  doctor_check "$(msg doctor.kwin)" kwin_reachable
  doctor_check "$(msg doctor.package)" package_installed
  doctor_check "$(msg doctor.plugin)" kwin_plugin_enabled
  doctor_check "$(msg doctor.loaded)" kwin_script_loaded "$PLUGIN_ID"
  doctor_gestures
  doctor_log
}

format_value() {
  local key=$1 value=$2 type unit
  type=$(registry_field "$key" type)
  unit=$(registry_field "$key" unit)
  case $type in
    bool) if [[ $value == true ]]; then msg value.on; else msg value.off; fi ;;
    enum) if msg_exists "choice.$value"; then msg "choice.$value"; else printf '%s' "$value"; fi ;;
    color) if [[ $value == highlight ]]; then msg value.highlight; else printf '%s' "$value"; fi ;;
    int)
      if [[ $key == IconSize && $value == 0 ]]; then msg value.auto; else printf '%s%s' "$value" "${unit:+ $unit}"; fi
      ;;
    *) printf '%s' "$value" ;;
  esac
}

list_setting_line() {
  local key=$1
  printf '  %s %s %s\n' "$(fit "$key" 26)" "$(fit "$(format_value "$key" "$(cfg_get "$key")")" 16)" \
    "$(msg "setting.$(registry_pattern "$key").short")"
}

list_settings() {
  local section key id field
  for section in general appearance behavior; do
    say "$(style 1 "$(msg "list.section.$section")")"
    for key in $(registry_keys "$section"); do list_setting_line "$key"; done
    say ""
  done
  for id in $(gesture_ids); do
    say "$(style 1 "$(msg list.section.gesture "$id")")"
    for field in "${GESTURE_FIELDS[@]}"; do list_setting_line "$id.$field"; done
    say ""
  done
}

readonly -a GESTURE_TABLE_WIDTHS=(16 4 8 11 12 11)

# Character-aligned columns (printf pads bytes, which breaks with umlauts and ✔).
table_row() {
  local -a cells=("$@")
  local index line=""
  for index in "${!GESTURE_TABLE_WIDTHS[@]}"; do
    line+="$(fit "${cells[index]}" "${GESTURE_TABLE_WIDTHS[index]}") "
  done
  say "$line${cells[-1]}"
}

list_gestures() {
  local id on
  local -a head
  IFS='|' read -r -a head <<<"$(msg list.head.gestures)"
  table_row "${head[@]}"
  for id in $(gesture_ids); do
    on="-"
    gesture_enabled "$id" && on="✔"
    table_row "$id" "$on" "$(gesture_field "$id" Fingers)" "$(gesture_field "$id" Axis)" \
      "$(gesture_field "$id" Device)" "$(gesture_field "$id" Source)" "$(gesture_field "$id" View)"
  done
}

list_choices() {
  local key=$1 choice
  for choice in $(registry_choices "$key"); do
    printf '  %-15s %s\n' "$choice" "$(msg "desc.$choice")"
  done
}

cmd_list() {
  case ${1:-settings} in
    settings) list_settings ;;
    gestures) list_gestures ;;
    views) list_choices "*.View" ;;
    sources) list_choices "*.Source" ;;
    *) die "$EXIT_USAGE" "$(msg err.unknown_option "$1")" ;;
  esac
}

cmd_get() {
  [[ $# -eq 1 ]] || die "$EXIT_USAGE" "$(msg err.missing_args get)"
  key_known "$1" || die "$EXIT_USAGE" "$(msg err.unknown_key "$1")"
  say "$(cfg_get "$1")"
}

# Reports the effect of a stored change: reloaded, or pending until install.
report_applied() {
  local status=0
  config_apply || status=$?
  case $status in
    0) mark_ok "$(msg info.loaded)" ;;
    2) say "$(msg info.saved_not_installed)" ;;
    *) mark_fail "$(msg info.not_loaded "$PLUGIN_ID")" ;;
  esac
}

cmd_set() {
  [[ $# -eq 2 ]] || die "$EXIT_USAGE" "$(msg err.missing_args set)"
  cfg_set "$1" "$2" || exit
  say "$(msg info.saved "$1" "$(cfg_get "$1")")"
  report_applied
}

cmd_reset() {
  [[ $# -eq 1 ]] || die "$EXIT_USAGE" "$(msg err.missing_args reset)"
  if [[ $1 == --all ]]; then
    cfg_purge
    cfg_write ConfigVersion "$CONFIG_VERSION"
    gestures_init
    package_installed && kwin_plugin_set "$PLUGIN_ID" true
    say "$(msg info.reset_all)"
  else
    cfg_reset "$1" || exit
    say "$(msg info.saved "$1" "$(cfg_get "$1")")"
  fi
  report_applied
}

gesture_options_to_fields() {
  local -n target_fields=$1
  shift
  local option field
  while (($#)); do
    option=$1
    case $option in
      --fingers) field=Fingers ;;
      --axis) field=Axis ;;
      --device) field=Device ;;
      --source) field=Source ;;
      --view) field=View ;;
      *) die "$EXIT_USAGE" "$(msg err.unknown_option "$option")" ;;
    esac
    (($# >= 2)) || die "$EXIT_USAGE" "$(msg err.missing_args gesture)"
    target_fields+=("$field=$2")
    shift 2
  done
}

gesture_add_with_defaults() {
  local id=$1 device=touchpad pair free
  shift
  local -a fields=("$@")
  for pair in "${fields[@]}"; do
    case $pair in
      Fingers=* | Axis=*) gesture_add "$id" "${fields[@]}"; return ;;
      Device=*) device=${pair#*=} ;;
    esac
  done
  if ! free=$(gesture_free_combination "$device"); then
    report_error "$(msg err.no_free_combination "$device")"
    return "$EXIT_USAGE"
  fi
  gesture_add "$id" "${fields[@]}" "Fingers=${free% *}" "Axis=${free#* }"
}

cmd_gesture() {
  local action=${1:-} id=${2:-}
  [[ -n $action && -n $id ]] || die "$EXIT_USAGE" "$(msg err.missing_args gesture)"
  shift 2
  case $action in
    add)
      local -a fields=()
      gesture_options_to_fields fields "$@"
      gesture_add_with_defaults "$id" "${fields[@]}" || exit
      say "$(msg info.gesture_added "$id" "$(gesture_summary "$id")")"
      ;;
    remove)
      gesture_remove "$id" || exit
      say "$(msg info.gesture_removed "$id")"
      ;;
    enable | disable)
      gesture_require "$id" || exit
      local value=true
      [[ $action == disable ]] && value=false
      cfg_set "$id.Enabled" "$value" || exit
      say "$(msg info.saved "$id.Enabled" "$value")"
      ;;
    show)
      gesture_require "$id" || exit
      local field
      for field in "${GESTURE_FIELDS[@]}"; do list_setting_line "$id.$field"; done
      return 0
      ;;
    *) die "$EXIT_USAGE" "$(msg err.unknown_command "gesture $action")" ;;
  esac
  report_applied
}

help_setting() {
  local key=$1 pattern current="" type
  pattern=$(registry_pattern "$key")
  type=$(registry_field "$key" type)
  msg help.setting.head "$key" "$type" "$(setting_default "$key")"
  say "  $(msg "setting.$pattern.short")"
  if msg_exists "setting.$pattern.detail"; then say "  $(msg "setting.$pattern.detail")"; fi
  msg help.setting.range "$(setting_expectation "$key")"
  if [[ $key == \** ]]; then
    msg help.gesture_key "${key#*.}" "${key#*.}"
    return 0
  fi
  if command -v kreadconfig6 >/dev/null && key_known "$key"; then current=$(cfg_get "$key"); fi
  if [[ -n $current ]]; then msg help.setting.current "$current"; fi
  msg help.setting.example "$SCRIPT_NAME" "$key" "$(setting_default "$key")"
}

cmd_help() {
  local topic=${1:-}
  if [[ -z $topic ]]; then
    msg help.usage "$APP_NAME" "$APP_VERSION" "$APP_VENDOR" "$APP_LICENSE" "$SCRIPT_NAME" \
      "$SCRIPT_NAME" "$SCRIPT_NAME" "$SCRIPT_NAME" "$SCRIPT_NAME"
  elif msg_exists "help.cmd.$topic"; then
    msg "help.cmd.$topic"
  elif registry_entry "$topic" >/dev/null; then
    help_setting "$topic"
  elif registry_entry "*.$topic" >/dev/null; then
    help_setting "*.$topic"
  else
    die "$EXIT_USAGE" "$(msg err.unknown_topic "$topic")"
  fi
}

# ═══ 13 Terminal menu (TUI) ══════════════════════════════════════════════════

TUI_ACTIVE=false
TUI_STTY=""
TUI_KEY=""
TUI_STATUS=""
TUI_DIRTY=false
TUI_ROWS=24
TUI_COLS=80
TUI_LABELS=()
TUI_VALUES=()
TUI_HINTS=()
TUI_ITEMS=()
TUI_REPLY=""

readonly -a TUI_MAIN_MENU=(
  "gestures|tui_screen_gestures"
  "appearance|tui_screen_section appearance"
  "behavior|tui_screen_section behavior"
  "general|tui_screen_section general"
  "status|tui_screen_status"
  "install|tui_action_install"
  "uninstall|tui_action_uninstall"
  "quit|"
)

tui_enter() {
  TUI_STTY=$(stty -g)
  stty -echo
  printf '\e[?1049h\e[?25l'
  TUI_ACTIVE=true
}

tui_leave() {
  printf '\e[?25h\e[?1049l'
  stty "$TUI_STTY"
  TUI_ACTIVE=false
}

tui_size() {
  local rows cols
  if read -r rows cols < <(stty size 2>/dev/null) && [[ $rows =~ ^[0-9]+$ && $cols =~ ^[0-9]+$ ]]; then
    TUI_ROWS=$rows TUI_COLS=$cols
  fi
}

# Normalised key names: up down left right pgup pgdn delete enter space esc timeout char:<c>
tui_read_key() {
  local timeout=$1 key rest=""
  local -a options=()
  [[ -n $timeout ]] && options=(-t "$timeout")
  TUI_KEY=timeout
  IFS= read -rsn1 "${options[@]}" key || return 0
  case $key in
    $'\e')
      IFS= read -rsn2 -t 0.02 rest || true
      case $rest in
        '[A' | 'OA') TUI_KEY=up ;;
        '[B' | 'OB') TUI_KEY=down ;;
        '[C' | 'OC') TUI_KEY=right ;;
        '[D' | 'OD') TUI_KEY=left ;;
        '[5' | '[6' | '[3')
          IFS= read -rsn1 -t 0.02 _ || true # the closing "~"
          case $rest in '[5') TUI_KEY=pgup ;; '[6') TUI_KEY=pgdn ;; *) TUI_KEY=delete ;; esac
          ;;
        '') TUI_KEY=esc ;;
        *) TUI_KEY=unknown ;;
      esac
      ;;
    '') TUI_KEY=enter ;;
    ' ') TUI_KEY=space ;;
    *) TUI_KEY="char:$key" ;;
  esac
}

repeat_char() {
  local count=$1 char=$2 line
  ((count > 0)) || return 0
  printf -v line '%*s' "$count" ''
  printf '%s' "${line// /$char}"
}

# Pads or cuts TEXT to exactly WIDTH characters.
fit() {
  local text=$1 width=$2
  if ((${#text} > width)); then
    printf '%s' "${text:0:width-1}…"
  else
    printf '%s%s' "$text" "$(repeat_char $((width - ${#text})) ' ')"
  fi
}

tui_frame_line() { printf '│ %s │\e[K\n' "$(fit "$1" "$2")"; }

tui_frame_top() {
  local title=" $1 " right=" $APP_VENDOR " width=$2
  ((${#title} + ${#right} + 4 > width)) && right=""
  printf '╭─%s%s%s─╮\e[K\n' "$title" "$(repeat_char $((width - ${#title} - ${#right} - 4)) '─')" "$right"
}

tui_frame_bottom() {
  local keys=" $1 " width=$2
  ((${#keys} + 4 > width)) && keys=" "
  printf '╰─%s%s─╯\e[K' "$keys" "$(repeat_char $((width - ${#keys} - 3)) '─')"
}

tui_width() { if ((TUI_COLS < 80)); then printf '%d' "$TUI_COLS"; else printf '80'; fi; }

# Width of the label column: the longest label, at most 55 % of the row.
tui_label_width() {
  local inner=$1 label longest=0
  for label in "${TUI_LABELS[@]}"; do ((${#label} > longest)) && longest=${#label}; done
  ((longest + 2 > inner * 55 / 100)) && longest=$((inner * 55 / 100 - 2))
  printf '%d' $((longest + 2))
}

tui_row_text() {
  local index=$1 selected=$2 label_width=$3 marker="  "
  ((index == selected)) && marker="▸ "
  if [[ -z ${TUI_VALUES[index]} ]]; then
    printf '%s%s' "$marker" "${TUI_LABELS[index]}"
  else
    printf '%s%s %s' "$marker" "$(fit "${TUI_LABELS[index]}" "$label_width")" "${TUI_VALUES[index]}"
  fi
}

tui_draw() {
  local title=$1 selected=$2 keys=$3 width inner height offset=0 i line hint buffer label_width
  tui_size
  width=$(tui_width)
  inner=$((width - 4))
  label_width=$(tui_label_width "$inner")
  height=$((TUI_ROWS - 7))
  ((height < 3)) && height=3
  ((selected >= height)) && offset=$((selected - height + 1))
  hint=$TUI_STATUS
  if [[ -z $hint ]] && ((selected >= 0 && selected < ${#TUI_HINTS[@]})); then hint=${TUI_HINTS[selected]}; fi
  TUI_STATUS=""
  buffer=$'\e[H'
  buffer+=$(tui_frame_top "$title" "$width")$'\n'
  buffer+=$(tui_frame_line "" "$inner")$'\n'
  for ((i = offset; i < offset + height; i++)); do
    if ((i < ${#TUI_LABELS[@]})); then
      line=$(fit "$(tui_row_text "$i" "$selected" "$label_width")" "$inner")
      ((i == selected)) && line=$'\e[7m'"$line"$'\e[27m'
      buffer+="│ $line │"$'\e[K\n'
    else
      buffer+=$(tui_frame_line "" "$inner")$'\n'
    fi
  done
  buffer+="├$(repeat_char $((width - 2)) '─')┤"$'\e[K\n'
  buffer+=$(tui_frame_line "$hint" "$inner")$'\n'
  buffer+=$(tui_frame_bottom "$keys" "$width")$'\e[J'
  printf '%s' "$buffer"
}

tui_bottom_prompt() {
  printf '\e[%d;1H\e[K%s' "$TUI_ROWS" "$1"
}

# Asks for a line of text on the bottom row; the answer is left in TUI_REPLY.
tui_prompt() {
  local label=$1 default=$2
  tui_bottom_prompt ""
  printf '\e[?25h'
  stty echo
  IFS= read -r -e -i "$default" -p "$label: " TUI_REPLY || TUI_REPLY=$default
  stty -echo
  printf '\e[?25l'
}

tui_confirm() {
  tui_bottom_prompt "$1 "
  tui_read_key ""
  [[ $TUI_KEY == char:[yYjJ] ]]
}

# Short while changes wait to be applied; otherwise slow polling notices terminal resizes,
# because Bash restarts a pending read after SIGWINCH instead of returning.
tui_idle_timeout() { if $TUI_DIRTY; then printf '0.4'; else printf '1'; fi; }

tui_size_key() { stty size 2>/dev/null || true; }

# Reloads KWin once the user pauses, so holding a key does not reload on every step.
tui_apply_pending() {
  $TUI_DIRTY || return 0
  TUI_DIRTY=false
  local status=0
  config_apply >/dev/null 2>&1 || status=$?
  case $status in
    0) TUI_STATUS=$(msg tui.status.applied) ;;
    2) TUI_STATUS=$(msg tui.status.saved) ;;
    *) TUI_STATUS=$(msg tui.status.apply_failed) ;;
  esac
}

# Runs one list screen: FILL builds the rows, HANDLE gets other keys and returns 1 to leave.
tui_loop() {
  local title=$1 keys=$2 index=0 count=0 redraw=true size
  local -a fill handle
  read -r -a fill <<<"$3"
  read -r -a handle <<<"$4"
  size=$(tui_size_key)
  while true; do
    if $redraw; then
      "${fill[@]}"
      count=${#TUI_LABELS[@]}
      ((index >= count)) && index=$((count > 0 ? count - 1 : 0))
      tui_draw "$title" "$index" "$keys"
    fi
    redraw=true
    tui_read_key "$(tui_idle_timeout)"
    case $TUI_KEY in
      up) index=$((index > 0 ? index - 1 : 0)) ;;
      down) index=$((index + 1 < count ? index + 1 : index)) ;;
      timeout)
        if $TUI_DIRTY; then
          tui_apply_pending
        elif [[ $(tui_size_key) == "$size" ]]; then
          redraw=false
        fi
        size=$(tui_size_key)
        ;;
      *) "${handle[@]}" "$index" || break ;;
    esac
  done
  tui_apply_pending
}

# Word-wraps each line of TEXT to WIDTH characters, keeping its indentation.
wrap_text() {
  local text=$1 width=$2 line indent word current
  while IFS= read -r line; do
    indent=${line%%[! ]*}
    current=$indent
    for word in $line; do
      if [[ $current != "$indent" ]] && ((${#current} + 1 + ${#word} > width)); then
        say "$current"
        current="$indent  $word"
      elif [[ $current == "$indent" ]]; then
        current+=$word
      else
        current+=" $word"
      fi
    done
    say "$current"
  done <<<"$text"
}

tui_show_text() {
  local title=$1 text=$2 offset=0 height i
  local -a lines
  tui_size
  mapfile -t lines < <(wrap_text "$text" $(($(tui_width) - 6)))
  while true; do
    tui_size
    height=$((TUI_ROWS - 7))
    TUI_LABELS=() TUI_VALUES=() TUI_HINTS=()
    for ((i = offset; i < ${#lines[@]}; i++)); do
      TUI_LABELS+=("${lines[i]}")
      TUI_VALUES+=("")
    done
    tui_draw "$title" -1 "$(msg tui.keys.text)"
    tui_read_key ""
    case $TUI_KEY in
      up) offset=$((offset > 0 ? offset - 1 : 0)) ;;
      down) offset=$((offset + height < ${#lines[@]} ? offset + 1 : offset)) ;;
      *) return 0 ;;
    esac
  done
}

tui_run_captured() {
  local title=$1 output
  shift
  output=$(COLOR=false && "$@" 2>&1) || true
  tui_show_text "$title" "$output"
}

# ─── Main menu ───

tui_fill_main() {
  local entry name count=0 id
  TUI_LABELS=() TUI_VALUES=() TUI_HINTS=() TUI_ITEMS=()
  for id in $(gesture_ids); do gesture_enabled "$id" && count=$((count + 1)); done
  for entry in "${TUI_MAIN_MENU[@]}"; do
    name=${entry%%|*}
    TUI_LABELS+=("$(msg "tui.menu.$name")")
    TUI_HINTS+=("$(msg "tui.menu.$name.hint")")
    TUI_ITEMS+=("${entry#*|}")
    case $name in
      gestures) TUI_VALUES+=("$(msg tui.gestures.count "$count")") ;;
      general) TUI_VALUES+=("$(format_value Language "$(cfg_get Language)")") ;;
      status) if package_installed; then TUI_VALUES+=("$(msg status.installed "$(package_version)")"); else TUI_VALUES+=("$(msg status.not_installed)"); fi ;;
      *) TUI_VALUES+=("") ;;
    esac
  done
}

tui_handle_main() {
  local index=$1
  local -a action
  case $TUI_KEY in
    enter | right)
      read -r -a action <<<"${TUI_ITEMS[index]}"
      ((${#action[@]} > 0)) || return 1
      "${action[@]}"
      ;;
    esc | char:q) return 1 ;;
  esac
  return 0
}

# ─── Settings lists ───

tui_fill_settings() {
  local key
  TUI_LABELS=() TUI_VALUES=() TUI_HINTS=() TUI_ITEMS=()
  for key in "$@"; do
    TUI_ITEMS+=("$key")
    TUI_LABELS+=("$(msg "setting.$(registry_pattern "$key").label")")
    TUI_VALUES+=("◂ $(format_value "$key" "$(cfg_get "$key")") ▸")
    TUI_HINTS+=("$(msg "setting.$(registry_pattern "$key").short")")
  done
}

tui_fill_section() {
  local -a keys
  mapfile -t keys < <(registry_keys "$1")
  tui_fill_settings "${keys[@]}"
}

tui_fill_gesture() {
  local id=$1 field
  local -a keys=()
  for field in "${GESTURE_FIELDS[@]}"; do keys+=("$id.$field"); done
  tui_fill_settings "${keys[@]}"
}

# Next value for KEY when stepping DIRECTION (+1/-1) by COUNT steps.
setting_step_value() {
  local key=$1 current=$2 direction=$3 count=$4 type constraint step choices index
  type=$(registry_field "$key" type)
  constraint=$(registry_field "$key" constraint)
  step=$(registry_field "$key" step)
  case $type in
    bool) if [[ $current == true ]]; then printf 'false'; else printf 'true'; fi ;;
    enum | color)
      if [[ $type == enum ]]; then
        mapfile -t choices < <(registry_choices "$key")
      else
        choices=("${COLOR_PRESETS[@]}")
      fi
      for index in "${!choices[@]}"; do [[ ${choices[index]} == "$current" ]] && break; done
      [[ ${choices[index]} == "$current" ]] || index=0
      printf '%s' "${choices[(index + direction + ${#choices[@]}) % ${#choices[@]}]}"
      ;;
    int)
      local value=$((10#$current + direction * count * step))
      local low=${constraint%%..*} high=${constraint##*..}
      ((value < low)) && value=$low
      ((value > high)) && value=$high
      printf '%d' "$value"
      ;;
    real)
      local milli low high
      milli=$(($(to_milli "$current") + direction * count * $(to_milli "$step")))
      low=$(to_milli "${constraint%%..*}") high=$(to_milli "${constraint##*..}")
      ((milli < low)) && milli=$low
      ((milli > high)) && milli=$high
      printf '%d.%d' $((milli / 1000)) $((milli % 1000 / 100))
      ;;
  esac
}

tui_store() {
  local key=$1 value=$2 error
  if error=$(cfg_set "$key" "$value" 2>&1 >/dev/null); then
    TUI_DIRTY=true
    [[ $key == Language ]] && UI_LANG=$(lang_resolve "$value")
  else
    TUI_STATUS=${error#*✘ }
  fi
}

tui_handle_setting() {
  local index=$1 key type current
  key=${TUI_ITEMS[index]}
  type=$(registry_field "$key" type)
  current=$(cfg_get "$key")
  case $TUI_KEY in
    left) tui_store "$key" "$(setting_step_value "$key" "$current" -1 1)" ;;
    right) tui_store "$key" "$(setting_step_value "$key" "$current" 1 1)" ;;
    pgdn) tui_store "$key" "$(setting_step_value "$key" "$current" -1 10)" ;;
    pgup) tui_store "$key" "$(setting_step_value "$key" "$current" 1 10)" ;;
    enter | space)
      case $type in
        bool | enum) tui_store "$key" "$(setting_step_value "$key" "$current" 1 1)" ;;
        *)
          tui_prompt "$(msg "setting.$(registry_pattern "$key").label")" "$current"
          tui_store "$key" "$TUI_REPLY"
          ;;
      esac
      ;;
    char:r) tui_store "$key" "$(setting_default "$key")" ;;
    'char:?') tui_show_text "$(msg tui.title.help)" "$(help_setting "$key")" ;;
    esc | char:q) return 1 ;;
  esac
  return 0
}

tui_screen_section() {
  tui_loop "$(msg "tui.title.$1")" "$(msg tui.keys.settings)" "tui_fill_section $1" tui_handle_setting
}

tui_screen_gesture() {
  tui_loop "$(msg tui.title.gesture "$1")" "$(msg tui.keys.settings)" "tui_fill_gesture $1" tui_handle_setting
}

# ─── Gestures list ───

tui_gesture_value() {
  local id=$1 value conflicts
  value=$(gesture_summary "$id")
  conflicts=$(gesture_builtin_conflicts "$id")
  [[ -n $conflicts ]] && value+="  (!)"
  printf '%s' "$value"
}

tui_fill_gestures() {
  local id mark conflict
  TUI_LABELS=() TUI_VALUES=() TUI_HINTS=() TUI_ITEMS=()
  for id in $(gesture_ids); do
    mark="[ ]"
    gesture_enabled "$id" && mark="[✔]"
    TUI_ITEMS+=("$id")
    TUI_LABELS+=("$mark $id")
    TUI_VALUES+=("$(tui_gesture_value "$id")")
    conflict=$(gesture_builtin_conflicts "$id")
    conflict=${conflict%%$'\n'*}
    TUI_HINTS+=("${conflict:+$(msg "$conflict")}")
  done
  TUI_ITEMS+=("")
  TUI_LABELS+=("$(msg tui.gestures.new)")
  TUI_VALUES+=("")
  TUI_HINTS+=("$(msg tui.gestures.new.hint)")
}

tui_new_gesture() {
  local id error
  tui_prompt "$(msg tui.prompt.gesture_id)" ""
  id=$TUI_REPLY
  [[ -n $id ]] || return 0
  if error=$(gesture_add_with_defaults "$id" 2>&1 >/dev/null); then
    TUI_DIRTY=true
    tui_screen_gesture "$id"
  else
    TUI_STATUS=${error#*✘ }
  fi
}

tui_handle_gestures() {
  local index=$1 id
  id=${TUI_ITEMS[index]}
  case $TUI_KEY in
    enter | right) if [[ -z $id ]]; then tui_new_gesture; else tui_screen_gesture "$id"; fi ;;
    space)
      [[ -n $id ]] || return 0
      if gesture_enabled "$id"; then tui_store "$id.Enabled" false; else tui_store "$id.Enabled" true; fi
      ;;
    delete | char:d)
      [[ -n $id ]] || return 0
      if tui_confirm "$(msg tui.confirm.remove "$id")"; then
        gesture_remove "$id" && TUI_DIRTY=true
      fi
      ;;
    esc | char:q) return 1 ;;
  esac
  return 0
}

tui_screen_gestures() {
  tui_loop "$(msg tui.title.gestures)" "$(msg tui.keys.list)" tui_fill_gestures tui_handle_gestures
}

# ─── Actions ───

tui_screen_status() {
  tui_run_captured "$(msg tui.title.status)" cmd_doctor
}

tui_action_install() {
  TUI_DIRTY=false
  tui_run_captured "$(msg tui.title.output)" cmd_install
}

tui_action_uninstall() {
  tui_confirm "$(msg tui.confirm.uninstall)" || return 0
  tui_run_captured "$(msg tui.title.output)" cmd_uninstall
}


tui_run() {
  [[ -t 0 && -t 1 ]] || die "$EXIT_USAGE" "$(msg err.no_tty)"
  env_require_commands
  COLOR=false
  tui_enter
  tui_loop "$(msg tui.title.main "$APP_NAME" "$APP_VERSION")" "$(msg tui.keys.menu)" tui_fill_main tui_handle_main
}

# ═══ 14 Embedded KWin script ═════════════════════════════════════════════════
# One function per file; the heredocs are quoted, so nothing is substituted at
# install time. All settings reach the QML through KWin.readConfig.

readonly -a QML_FILES=(
  "Main.qml|qml_main"
  "Config.qml|qml_config"
  "common.js|qml_common_js"
  "Switcher.qml|qml_switcher"
  "GestureInput.qml|qml_gesture_input"
  "Controller.qml|qml_controller"
  "Overlay.qml|qml_overlay"
  "sources/windows.qml|qml_source_windows"
  "sources/activities.qml|qml_source_activities"
  "views/parts/Glow.qml|qml_part_glow"
  "views/parts/Card.qml|qml_part_card"
  "views/iconcarousel.qml|qml_view_iconcarousel"
  "views/largeicons.qml|qml_view_largeicons"
  "views/thumbnailgrid.qml|qml_view_thumbnailgrid"
  "views/coverswitch.qml|qml_view_coverswitch"
  "views/flipswitch.qml|qml_view_flipswitch"
)

qml_metadata() {
  cat <<EOF
{
    "KPackageStructure": "KWin/Script",
    "KPlugin": {
        "Authors": [ { "Name": "${APP_VENDOR}" } ],
        "Description": "Touchpad swipe gestures: app carousel, activity switcher and more",
        "EnabledByDefault": false,
        "Icon": "preferences-desktop-gestures-touch",
        "Id": "${PLUGIN_ID}",
        "License": "${APP_LICENSE}",
        "Name": "Swipe Gestures (App-Karussell)",
        "Version": "${APP_VERSION}"
    },
    "X-Plasma-API": "declarativescript"
}
EOF
}

js_list() {
  local item out=""
  for item in "$@"; do out+="${out:+, }\"$item\""; done
  printf '%s' "$out"
}

qml_defaults_js() {
  local entry key type default constraint min max choices preset id pair
  printf '.pragma library\n// Generated from the settings registry of %s %s. Do not edit.\n\n' "$APP_NAME" "$APP_VERSION"
  printf 'var defaultGestures = "%s";\n\nvar settings = {\n' "$DEFAULT_GESTURES"
  for entry in "${SETTINGS[@]}"; do
    IFS='|' read -r key type default constraint _ <<<"$entry"
    min=null max=null choices=""
    if [[ $type == int || $type == real ]]; then min=${constraint%%..*} max=${constraint##*..}; fi
    if [[ $type == enum ]]; then
      local -a list
      IFS=',' read -r -a list <<<"$constraint"
      choices=$(js_list "${list[@]}")
    fi
    printf '    "%s": { type: "%s", def: "%s", min: %s, max: %s, choices: [%s] },\n' \
      "$key" "$type" "$default" "$min" "$max" "$choices"
  done
  printf '};\n\nvar presets = {\n'
  for preset in "${GESTURE_PRESETS[@]}"; do
    id=${preset%%|*}
    for pair in ${preset#*|}; do printf '    "%s.%s": "%s",\n' "$id" "${pair%%=*}" "${pair#*=}"; done
  done
  printf '};\n'
}

qml_entry() {
  cat <<'EOF'
import QtQuick

// Stable entry point; keep it unchanged across versions. KWin keeps compiled QML cached
// by URL until it restarts, so each build lives in its own directory, chosen through
// the BuildId setting. The pattern keeps that path inside this package.
Loader {
    readonly property string buildId: String(KWin.readConfig("BuildId", ""))
    source: /^[0-9][0-9.-]*$/.test(buildId) ? "build-" + buildId + "/Main.qml" : ""
}
EOF
}

qml_main() {
  cat <<'EOF'
import QtQuick
import QtQml.Models

Item {
    id: main

    Config {
        id: config
    }

    Instantiator {
        model: config.gestures
        delegate: Switcher {
            required property var modelData
            gesture: modelData
            appearance: config.appearance
            behavior: config.behavior
        }
    }
}
EOF
}

qml_config() {
  cat <<'EOF'
import QtQuick
import "defaults.js" as Defaults

// Reads [Script-appkarussell] once; every other component only sees clean values.
QtObject {
    id: config

    readonly property var appearance: ({
        iconSize: value("IconSize"),
        focusScale: value("FocusScale") / 100,
        spacing: value("Spacing") / 100,
        visibleItems: value("VisibleItems"),
        glowEnabled: value("GlowEnabled"),
        glowStrength: value("GlowStrength") / 100,
        glowSize: value("GlowSize") / 100,
        glowColor: value("GlowColor"),
        backgroundOpacity: value("BackgroundOpacity") / 100,
        cornerRadius: value("CornerRadius"),
        showCaption: value("ShowCaption"),
        fadeDuration: value("FadeDuration"),
        placement: value("Placement"),
        screen: value("Screen")
    })

    readonly property var behavior: ({
        detent: value("Detent") / 100,
        edgeScroll: value("EdgeScroll"),
        edgeDelay: value("EdgeDelay"),
        edgeSpeedMin: value("EdgeSpeedMin") / 10,
        edgeSpeedMax: Math.max(value("EdgeSpeedMin"), value("EdgeSpeedMax")) / 10,
        edgeRamp: value("EdgeRamp"),
        timeout: value("Timeout"),
        startThreshold: value("StartThreshold")
    })

    readonly property var gestures: readGestures()

    function specFor(key) {
        return Defaults.settings[key] || Defaults.settings["*." + key.split(".").slice(1).join(".")];
    }

    function fallbackFor(key, spec) {
        return Defaults.presets[key] !== undefined ? Defaults.presets[key] : spec.def;
    }

    function parse(spec, text) {
        switch (spec.type) {
        case "bool":
            return text === "true" ? true : text === "false" ? false : null;
        case "int":
        case "real": {
            const number = Number(text);
            return text !== "" && isFinite(number) && number >= spec.min && number <= spec.max ? number : null;
        }
        case "enum":
            return spec.choices.indexOf(text) >= 0 ? text : null;
        case "color":
            return text === "highlight" || /^#[0-9a-fA-F]{6}$/.test(text) ? text : null;
        }
        return null;
    }

    function value(key) {
        const spec = specFor(key);
        const fallback = fallbackFor(key, spec);
        const stored = KWin.readConfig(key, fallback);
        return parse(spec, String(stored ?? fallback)) ?? parse(spec, fallback);
    }

    function readGestures() {
        const ids = String(KWin.readConfig("Gestures", Defaults.defaultGestures)).split(",");
        const taken = {};
        const result = [];
        for (const id of ids) {
            if (!/^[a-z][a-z0-9-]{0,23}$/.test(id) || !value(id + ".Enabled")) {
                continue;
            }
            const gesture = {
                id: id,
                fingers: value(id + ".Fingers"),
                axis: value(id + ".Axis"),
                device: value(id + ".Device"),
                source: value(id + ".Source"),
                view: value(id + ".View"),
                sensitivity: value(id + ".Sensitivity"),
                autoSensitivity: value(id + ".AutoSensitivity"),
                invert: value(id + ".Invert"),
                wrap: value(id + ".Wrap"),
                scope: value(id + ".Scope")
            };
            const signature = gesture.fingers + "/" + gesture.axis + "/" + gesture.device;
            if (taken[signature]) {
                console.warn("appkarussell: gesture", id, "duplicates", taken[signature], "and is ignored");
                continue;
            }
            taken[signature] = id;
            result.push(gesture);
        }
        return result;
    }
}
EOF
}

qml_common_js() {
  cat <<'EOF'
.pragma library

function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
}

// Index into a list of n items for list position k; -1 when outside and not wrapping.
function indexAt(k, n, wrap) {
    if (n <= 0) {
        return -1;
    }
    if (wrap) {
        return ((k % n) + n) % n;
    }
    return k >= 0 && k < n ? k : -1;
}

function itemAt(items, k, wrap) {
    const index = indexAt(k, items.length, wrap);
    return index >= 0 ? items[index] : null;
}

function currentIndex(position, n, wrap) {
    const k = Math.round(position);
    return wrap ? indexAt(k, n, true) : (n > 0 ? clamp(k, 0, n - 1) : -1);
}

function captionOf(item) {
    return item ? (item.window ? item.window.caption : item.caption) : "";
}

function iconOf(item) {
    return item ? (item.window ? item.window.icon : item.icon) : "";
}

function iconSize(appearance, screenHeight) {
    if (appearance.iconSize > 0) {
        return Math.max(16, appearance.iconSize);
    }
    return clamp(Math.round(screenHeight * 0.065), 56, 88);
}

// Fades items towards the edges; when everything fits, each item appears once
// even though the list wraps.
function edgeOpacity(d, n, maxVisible, wrap) {
    const fits = n <= maxVisible;
    const half = fits ? n / 2 : (maxVisible - 1) / 2;
    if (wrap && fits) {
        return d < 0 ? clamp((d + half) / 0.5, 0, 1) : clamp((half + 0.5 - d) / 0.5, 0, 1);
    }
    return clamp((half + 0.5 - Math.abs(d)) / 0.5, 0, 1);
}

function visibleHalf(n, maxVisible) {
    return n <= maxVisible ? n / 2 : (maxVisible - 1) / 2;
}
EOF
}

qml_switcher() {
  cat <<'EOF'
import QtQuick
import org.kde.kwin as KWinComponents

// One gesture: input → controller → this overlay, plus the source that supplies and activates
// items. The root is the overlay window itself: a Window declared inside an Item would be
// embedded into that Item and never show on its own.
Overlay {
    id: switcher

    required property var gesture
    required property var behavior

    readonly property QtObject source: sourceLoader.item

    view: gesture.view
    wrap: gesture.wrap
    items: source ? source.items : []
    position: controller.shown
    currentIndex: controller.currentIndex

    function handleMove(travel) {
        if (!controller.tracking && !start(travel)) {
            return;
        }
        controller.move(travel);
    }

    function start(travel) {
        if (Math.abs(travel) < behavior.startThreshold || !source
                || KWinComponents.Workspace.isEffectActive("overview")) {
            return false;
        }
        source.refresh();
        if (source.items.length < source.minimumCount) {
            return false;
        }
        controller.start(source.items.length, source.startIndex);
        open();
        return true;
    }

    Loader {
        id: sourceLoader
        Component.onCompleted: setSource("sources/" + switcher.gesture.source + ".qml",
                                         { scope: switcher.gesture.scope })
    }

    Connections {
        target: switcher.source
        function onInvalidated() {
            if (controller.tracking) {
                controller.abort();
            }
        }
        function onItemRemoved(index) {
            controller.removeAt(index);
        }
    }

    GestureInput {
        id: input
        gesture: switcher.gesture
        onMoved: travel => switcher.handleMove(travel)
        onReleased: controller.release()
    }

    Controller {
        id: controller
        gesture: switcher.gesture
        behavior: switcher.behavior
        maxTravel: input.maxTravel
        onFinished: index => {
            switcher.close();
            switcher.source.activate(index);
        }
        onAborted: switcher.close()
    }
}
EOF
}

qml_gesture_input() {
  cat <<'EOF'
import QtQuick
import org.kde.kwin as KWinComponents

// Both directions of one axis as a single signed travel (negative = left/up).
Item {
    id: input

    required property var gesture

    // KWin stops reporting progress after this travel (s_minimumDelta in gestures.h).
    readonly property real maxTravel: 200
    readonly property bool horizontal: gesture.axis === "horizontal"
    readonly property int device: gesture.device === "touchscreen"
        ? KWinComponents.SwipeGestureHandler.Device.Touchscreen
        : KWinComponents.SwipeGestureHandler.Device.Touchpad

    signal moved(real travel)
    signal released()

    KWinComponents.SwipeGestureHandler {
        id: backward
        direction: input.horizontal ? KWinComponents.SwipeGestureHandler.Direction.Left
                                    : KWinComponents.SwipeGestureHandler.Direction.Up
        fingerCount: input.gesture.fingers
        deviceType: input.device
        onProgressChanged: input.moved(-backward.progress * input.maxTravel)
        onActivated: input.released()
        onCancelled: input.released()
    }

    KWinComponents.SwipeGestureHandler {
        id: forward
        direction: input.horizontal ? KWinComponents.SwipeGestureHandler.Direction.Right
                                    : KWinComponents.SwipeGestureHandler.Direction.Down
        fingerCount: input.gesture.fingers
        deviceType: input.device
        onProgressChanged: input.moved(forward.progress * input.maxTravel)
        onActivated: input.released()
        onCancelled: input.released()
    }
}
EOF
}

qml_controller() {
  cat <<'EOF'
import QtQuick
import "common.js" as Common

// Turns finger travel into a list position: tempo, edge auto-scroll, detent, release detection.
Item {
    id: controller

    required property var gesture
    required property var behavior
    required property real maxTravel

    readonly property real baseStep: 60   // travel per item when there are only a few items

    property bool tracking: false
    property int count: 0
    property real position: 0
    readonly property real shown: detent(position)
    readonly property int currentIndex: Common.currentIndex(position, count, gesture.wrap)

    property real step: baseStep
    property real origin: 0
    property real fingerOffset: 0
    property real autoOffset: 0
    property int edgeDirection: 0
    property real edgeSince: 0
    property int endEvents: 0
    property bool movedAfterEnd: false

    signal finished(int index)
    signal aborted()

    // Slows the list down near each item, so it seems to click into place.
    function detent(p) {
        const k = Math.floor(p);
        const f = p - k;
        return k + f - behavior.detent * Math.sin(2 * Math.PI * f) / (2 * Math.PI);
    }

    function start(itemCount, startIndex) {
        count = itemCount;
        // Every item must be reachable within one swipe: half each way when wrapping.
        const reach = Math.max(1, gesture.wrap ? Math.ceil((itemCount - 1) / 2) : itemCount - 1);
        const autoStep = Math.min(baseStep, maxTravel / (reach + 0.35));
        step = (gesture.autoSensitivity ? autoStep : baseStep) / gesture.sensitivity;
        origin = startIndex;
        fingerOffset = 0;
        autoOffset = 0;
        edgeDirection = 0;
        endEvents = 0;
        position = origin;
        tracking = true;
        watchdog.restart();
    }

    function move(travel) {
        movedAfterEnd = true;
        watchdog.restart();
        fingerOffset = count > 1 ? -travel / step * (gesture.invert ? -1 : 1) : 0;
        updateEdge(travel);
        applyPosition();
    }

    function updateEdge(travel) {
        const atEdge = behavior.edgeScroll && count > 1 && Math.abs(travel) >= maxTravel - 0.5;
        if (!atEdge) {
            edgeDirection = 0;
            edgeTimer.stop();
        } else if (edgeDirection === 0) {
            edgeDirection = fingerOffset > 0 ? 1 : -1;
            edgeSince = Date.now();
            edgeTimer.start();
        }
    }

    function applyPosition() {
        const raw = origin + autoOffset + fingerOffset;
        position = gesture.wrap ? raw : Common.clamp(raw, 0, count - 1);
    }

    // KWin also ends a swipe when the fingers cross the start point; movement then
    // follows in the same event. A real release is one end without movement after it.
    function release() {
        if (!tracking) {
            return;
        }
        endEvents += 1;
        movedAfterEnd = false;
        if (endEvents === 1) {
            Qt.callLater(checkRelease);
        }
    }

    function checkRelease() {
        const released = endEvents === 1 && !movedAfterEnd;
        endEvents = 0;
        if (released && tracking) {
            finish();
        }
    }

    function finish() {
        stop();
        position = Math.round(position);
        finished(Common.currentIndex(position, count, gesture.wrap));
    }

    function abort() {
        stop();
        aborted();
    }

    function stop() {
        tracking = false;
        edgeTimer.stop();
        watchdog.stop();
    }

    // Keeps the selection on the same item when another one disappears.
    function removeAt(index) {
        if (!tracking) {
            return;
        }
        const current = currentIndex;
        count -= 1;
        if (count <= 0) {
            abort();
            return;
        }
        const fraction = position - Math.round(position);
        const target = Math.min(index < current ? current - 1 : current, count - 1);
        origin = target + fraction - autoOffset - fingerOffset;
        applyPosition();
    }

    Timer {
        id: edgeTimer
        interval: 16
        repeat: true
        onTriggered: {
            const b = controller.behavior;
            const held = Date.now() - controller.edgeSince - b.edgeDelay;
            if (held <= 0) {
                return;
            }
            const ramp = b.edgeRamp > 0 ? Math.min(1, held / b.edgeRamp) : 1;
            const speed = b.edgeSpeedMin + (b.edgeSpeedMax - b.edgeSpeedMin) * ramp;
            controller.autoOffset += controller.edgeDirection * speed * interval / 1000;
            if (!controller.gesture.wrap) {
                const low = -controller.origin - controller.fingerOffset;
                controller.autoOffset = Common.clamp(controller.autoOffset, low, low + controller.count - 1);
            }
            controller.applyPosition();
        }
    }

    Timer {
        id: watchdog
        interval: controller.behavior.timeout * 1000
        onTriggered: controller.abort()
    }
}
EOF
}

qml_overlay() {
  cat <<'EOF'
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWinComponents
import "common.js" as Common

// Frameless overlay that never takes focus; hosts one view and the caption of the selection.
Window {
    id: overlay

    required property var appearance
    property string view: "iconcarousel"
    property var items: []
    property real position: 0
    property int currentIndex: -1
    property bool wrap: true
    property rect screenRect: Qt.rect(0, 0, 1920, 1080)

    readonly property int padding: 18
    readonly property var currentItem: currentIndex >= 0 && currentIndex < items.length ? items[currentIndex] : null
    readonly property real captionHeight: appearance.showCaption ? Math.ceil(metrics.height * 1.4) : 0

    visible: false
    color: "transparent"
    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
    // Focus must stay with the window that is about to be activated.
    readonly property bool _q_showWithoutActivating: true

    width: Math.min(screenRect.width, Math.max(320, Math.ceil(viewLoader.implicitWidth)) + 2 * padding)
    height: Math.min(screenRect.height, padding + Math.ceil(viewLoader.implicitHeight) + captionHeight + padding)
    x: screenRect.x + Math.round((screenRect.width - width) / 2)
    y: screenRect.y + verticalOffset()

    function verticalOffset() {
        const free = screenRect.height - height;
        const share = appearance.placement === "top" ? 0.1 : appearance.placement === "bottom" ? 0.9 : 0.5;
        return Math.round(free * share);
    }

    function targetScreen() {
        const workspace = KWinComponents.Workspace;
        const order = workspace.screenOrder;
        const screen = appearance.screen === "primary" && order.length > 0 ? order[0] : workspace.activeScreen;
        const g = screen.geometry;
        return Qt.rect(g.x, g.y, g.width, g.height);
    }

    function open() {
        screenRect = targetScreen();
        hideTimer.stop();
        visible = true;
        content.opacity = 1;
    }

    function close() {
        content.opacity = 0;
        hideTimer.restart();
    }

    QtObject {
        id: host
        readonly property var items: overlay.items
        readonly property real position: overlay.position
        readonly property int currentIndex: overlay.currentIndex
        readonly property bool wrap: overlay.wrap
        readonly property var appearance: overlay.appearance
        readonly property rect screenRect: overlay.screenRect
    }

    FontMetrics {
        id: metrics
    }

    Timer {
        id: hideTimer
        interval: overlay.appearance.fadeDuration + 20
        onTriggered: overlay.visible = false
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        Behavior on opacity {
            NumberAnimation {
                duration: overlay.appearance.fadeDuration
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: overlay.appearance.cornerRadius
            color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                           Kirigami.Theme.backgroundColor.b, overlay.appearance.backgroundOpacity)
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                  Kirigami.Theme.textColor.b, 0.15)
        }

        Loader {
            id: viewLoader
            x: overlay.padding
            y: overlay.padding
            width: parent.width - 2 * overlay.padding
            height: Math.min(implicitHeight, parent.height - 2 * overlay.padding - overlay.captionHeight)
            Component.onCompleted: setSource("views/" + overlay.view + ".qml", { host: host })
        }

        Text {
            x: overlay.padding
            y: viewLoader.y + viewLoader.height + 4
            width: parent.width - 2 * overlay.padding
            visible: overlay.appearance.showCaption
            // Window titles come from applications and web pages; never render them as markup.
            textFormat: Text.PlainText
            text: Common.captionOf(overlay.currentItem)
            color: Kirigami.Theme.textColor
            font.bold: true
            elide: Text.ElideMiddle
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
EOF
}

qml_source_windows() {
  cat <<'EOF'
import QtQuick
import org.kde.kwin as KWinComponents

// Windows like Alt+Tab: most recently used first, current activity, desktop by scope.
Item {
    id: source

    property string scope: "desktop"
    readonly property int minimumCount: 1
    readonly property int startIndex: 0
    property var items: []
    property var recent: []

    signal invalidated()
    signal itemRemoved(int index)

    function contains(list, predicate) {
        for (let i = 0; i < list.length; ++i) {
            if (predicate(list[i])) {
                return true;
            }
        }
        return false;
    }

    function eligible(w) {
        const workspace = KWinComponents.Workspace;
        if (!w || w.deleted || !w.normalWindow || !w.wantsInput || w.skipSwitcher) {
            return false;
        }
        const desktop = workspace.currentDesktop;
        if (scope === "desktop" && !w.onAllDesktops && !contains(w.desktops, d => desktop && d.id === desktop.id)) {
            return false;
        }
        const activity = workspace.currentActivity;
        return !activity || w.activities.length === 0 || contains(w.activities, a => a === activity);
    }

    function touch(w) {
        if (w) {
            recent = [w].concat(recent.filter(x => x !== w));
        }
    }

    function refresh() {
        const workspace = KWinComponents.Workspace;
        const list = [];
        const add = w => {
            if (eligible(w) && list.indexOf(w) < 0) {
                list.push(w);
            }
        };
        add(workspace.activeWindow);
        recent.forEach(add);
        const stack = workspace.stackingOrder;
        for (let i = stack.length - 1; i >= 0; --i) {
            add(stack[i]);
        }
        items = list.map(w => ({ key: String(w.internalId), caption: "", icon: "", window: w }));
    }

    function activate(index) {
        const item = items[index];
        const workspace = KWinComponents.Workspace;
        if (item && !item.window.deleted && item.window !== workspace.activeWindow) {
            workspace.activeWindow = item.window;
        }
    }

    Component.onCompleted: {
        const stack = KWinComponents.Workspace.stackingOrder;
        const list = [];
        for (let i = stack.length - 1; i >= 0; --i) {
            list.push(stack[i]);
        }
        recent = list;
        touch(KWinComponents.Workspace.activeWindow);
    }

    Connections {
        target: KWinComponents.Workspace
        function onWindowActivated(window) {
            source.invalidated();
            source.touch(window);
        }
        function onWindowRemoved(window) {
            source.recent = source.recent.filter(w => w !== window);
            const index = source.items.findIndex(item => item.window === window);
            if (index >= 0) {
                source.items = source.items.filter((item, i) => i !== index);
                source.itemRemoved(index);
            }
        }
        function onCurrentDesktopChanged() {
            source.invalidated();
        }
        function onCurrentActivityChanged() {
            source.invalidated();
        }
    }
}
EOF
}

qml_source_activities() {
  cat <<'EOF'
import QtQuick
import org.kde.kwin as KWinComponents

// KDE activities in KWin's order, starting at the current one. KWin only knows their ids;
// names and icons come from the activity manager over D-Bus and are cached.
Item {
    id: source

    property string scope
    readonly property int minimumCount: 2
    property int startIndex: 0
    property var items: []
    property var names: ({})
    property var icons: ({})

    signal invalidated()
    signal itemRemoved(int index)

    function toItem(id) {
        return { key: id, caption: names[id] || id, icon: safeIcon(icons[id]), window: null };
    }

    // Icon names or local files only; Kirigami.Icon would also fetch remote URLs.
    function safeIcon(name) {
        return name && (/^[A-Za-z0-9._-]+$/.test(name) || /^\/[^:]*$/.test(name)) ? name : "activities";
    }

    function refresh() {
        const workspace = KWinComponents.Workspace;
        const ids = workspace.activities;
        items = ids.map(toItem);
        startIndex = Math.max(0, ids.indexOf(workspace.currentActivity));
        requestDetails(ids);
    }

    function activate(index) {
        const item = items[index];
        const workspace = KWinComponents.Workspace;
        if (item && item.key !== workspace.currentActivity) {
            workspace.currentActivity = item.key;
        }
    }

    function requestDetails(ids) {
        ids.forEach(id => {
            query("ActivityName", id, names);
            query("ActivityIcon", id, icons);
        });
    }

    function query(method, id, cache) {
        const call = dbusCall.createObject(source, { method: method, arguments: [id] });
        call.finished.connect(reply => {
            const value = reply && reply.length > 0 ? reply[0] : null;
            const text = value === null || value === undefined ? "" : String(value);
            if (text !== "" && cache[id] !== text) {
                cache[id] = text;
                items = items.map(item => toItem(item.key));
            }
            call.destroy();
        });
        call.failed.connect(() => call.destroy());
        call.call();
    }

    Component {
        id: dbusCall
        KWinComponents.DBusCall {
            service: "org.kde.ActivityManager"
            path: "/ActivityManager/Activities"
            dbusInterface: "org.kde.ActivityManager.Activities"
        }
    }

    Component.onCompleted: requestDetails(KWinComponents.Workspace.activities)

    Connections {
        target: KWinComponents.Workspace
        function onCurrentActivityChanged() {
            source.invalidated();
        }
        function onActivitiesChanged() {
            source.invalidated();
            source.requestDetails(KWinComponents.Workspace.activities);
        }
    }
}
EOF
}

qml_part_glow() {
  cat <<'EOF'
import QtQuick
import org.kde.kirigami as Kirigami

// Soft glow of stacked translucent discs, sized and tinted by the Glow* settings.
Item {
    id: glow

    required property real size
    required property var appearance
    readonly property color tint: appearance.glowColor === "highlight"
        ? Kirigami.Theme.highlightColor : appearance.glowColor

    width: size
    height: size
    visible: appearance.glowEnabled && appearance.glowStrength > 0 && opacity > 0.01

    Repeater {
        model: 12
        delegate: Rectangle {
            required property int index
            anchors.centerIn: parent
            width: glow.size * glow.appearance.glowSize * (1 - index * 0.041)
            height: width
            radius: width / 2
            color: index < 7
                ? Qt.rgba(glow.tint.r, glow.tint.g, glow.tint.b, 0.045 * glow.appearance.glowStrength)
                : Qt.rgba(1, 1, 1, 0.07 * glow.appearance.glowStrength)
        }
    }
}
EOF
}

qml_part_card() {
  cat <<'EOF'
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWinComponents
import "../../common.js" as Common

// A live window preview, or the item's icon where there is no window (e.g. activities).
Rectangle {
    id: card

    required property var item
    property bool selected: false

    radius: 10
    color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.06)
    border.width: selected ? 2 : 0
    border.color: Kirigami.Theme.highlightColor

    KWinComponents.WindowThumbnail {
        anchors.fill: parent
        anchors.margins: 6
        visible: card.item !== null && card.item.window !== null
        client: card.item ? card.item.window : null
    }

    Kirigami.Icon {
        readonly property bool hasWindow: card.item !== null && card.item.window !== null
        width: hasWindow ? Math.min(card.width, card.height) * 0.22 : Math.min(card.width, card.height) * 0.5
        height: width
        x: hasWindow ? 8 : (card.width - width) / 2
        y: hasWindow ? card.height - height - 8 : (card.height - height) / 2
        source: Common.iconOf(card.item)
    }
}
EOF
}

qml_view_iconcarousel() {
  cat <<'EOF'
import QtQuick
import org.kde.kirigami as Kirigami
import "../common.js" as Common
import "parts"

// Icons on a reel; the centre one is the selection, enlarged and glowing (the v0.5 look).
Item {
    id: view

    required property QtObject host
    readonly property var appearance: host.appearance
    readonly property int count: host.items.length
    readonly property real iconSize: Common.iconSize(appearance, host.screenRect.height)
    readonly property real spacing: iconSize * appearance.spacing
    readonly property real half: Common.visibleHalf(count, appearance.visibleItems)
    readonly property int cells: Math.ceil(half) + 1

    implicitWidth: Math.round(2 * Math.max(half, 0.5) * spacing + iconSize * appearance.focusScale + 20)
    implicitHeight: Math.round(iconSize * appearance.focusScale * 1.6)

    Repeater {
        model: view.count > 0 ? 2 * view.cells + 1 : 0

        delegate: Item {
            id: cell
            required property int index
            readonly property int k: Math.floor(view.host.position) - view.cells + index
            readonly property real d: k - view.host.position
            readonly property real nearness: Math.max(0, 1 - Math.abs(d))
            readonly property var item: Common.itemAt(view.host.items, k, view.host.wrap)

            width: view.iconSize
            height: view.iconSize
            x: (view.width - width) / 2 + d * view.spacing
            y: (view.height - height) / 2
            z: nearness
            scale: 1 + (view.appearance.focusScale - 1) * nearness
            opacity: Common.edgeOpacity(d, view.count, view.appearance.visibleItems, view.host.wrap)
                     * (0.7 + 0.3 * nearness)
            visible: item !== null && opacity > 0.01

            Glow {
                anchors.centerIn: parent
                size: view.iconSize
                appearance: view.appearance
                opacity: cell.nearness * cell.nearness
            }

            Kirigami.Icon {
                anchors.fill: parent
                source: Common.iconOf(cell.item)
            }
        }
    }
}
EOF
}

qml_view_largeicons() {
  cat <<'EOF'
import QtQuick
import org.kde.kirigami as Kirigami
import "../common.js" as Common
import "parts"

// Grid of large icons; a frame follows the selection row by row.
Item {
    id: view

    required property QtObject host
    readonly property var appearance: host.appearance
    readonly property int count: host.items.length
    readonly property real iconSize: Common.iconSize(appearance, host.screenRect.height) * 1.4
    readonly property real cellSize: iconSize * 1.7
    readonly property int columns: Math.max(1, Math.min(count, Math.floor(host.screenRect.width * 0.8 / cellSize)))
    readonly property int rows: Math.ceil(count / columns)
    readonly property int current: host.currentIndex

    implicitWidth: columns * cellSize
    implicitHeight: rows * cellSize

    Rectangle {
        width: view.cellSize - 8
        height: width
        x: (view.current % view.columns) * view.cellSize + 4
        y: Math.floor(view.current / view.columns) * view.cellSize + 4
        visible: view.current >= 0
        radius: 14
        color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g,
                       Kirigami.Theme.highlightColor.b, 0.2)
        border.width: 2
        border.color: Kirigami.Theme.highlightColor

        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    }

    Repeater {
        model: view.count

        delegate: Item {
            required property int index
            readonly property bool selected: index === view.current
            x: (index % view.columns) * view.cellSize
            y: Math.floor(index / view.columns) * view.cellSize
            width: view.cellSize
            height: view.cellSize

            Glow {
                anchors.centerIn: parent
                size: view.iconSize
                appearance: view.appearance
                opacity: parent.selected ? 1 : 0
            }

            Kirigami.Icon {
                anchors.centerIn: parent
                width: view.iconSize
                height: view.iconSize
                scale: parent.selected ? Math.sqrt(view.appearance.focusScale) : 1
                source: Common.iconOf(view.host.items[parent.index])
                Behavior on scale { NumberAnimation { duration: 90 } }
            }
        }
    }
}
EOF
}

qml_view_thumbnailgrid() {
  cat <<'EOF'
import QtQuick
import "../common.js" as Common
import "parts"

// Grid of live window previews; the selection gets a highlighted frame.
Item {
    id: view

    required property QtObject host
    readonly property int count: host.items.length
    readonly property int columns: Math.max(1, Math.min(Math.ceil(Math.sqrt(count)),
                                                         Math.floor(host.screenRect.width * 0.8 / 200)))
    readonly property int rows: Math.ceil(count / columns)
    readonly property real cellWidth: Math.min(320, host.screenRect.width * 0.8 / columns)
    readonly property real cellHeight: Math.min(cellWidth * 0.65, host.screenRect.height * 0.7 / Math.max(1, rows))
    readonly property real gap: 12

    implicitWidth: columns * cellWidth
    implicitHeight: rows * cellHeight

    Repeater {
        model: view.count

        delegate: Card {
            required property int index
            item: view.host.items[index]
            selected: index === view.host.currentIndex
            x: (index % view.columns) * view.cellWidth + view.gap / 2
            y: Math.floor(index / view.columns) * view.cellHeight + view.gap / 2
            width: view.cellWidth - view.gap
            height: view.cellHeight - view.gap
            scale: selected ? 1.04 : 1
            z: selected ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 90 } }
        }
    }
}
EOF
}

qml_view_coverswitch() {
  cat <<'EOF'
import QtQuick
import "../common.js" as Common
import "parts"

// Previews in a row; the centre one faces front, the side ones turn away in perspective.
Item {
    id: view

    required property QtObject host
    readonly property int count: host.items.length
    readonly property int maxVisible: 7
    readonly property int cells: Math.ceil(Common.visibleHalf(count, maxVisible)) + 1
    readonly property real cardWidth: Math.min(480, host.screenRect.width * 0.28)
    readonly property real cardHeight: cardWidth * 0.65

    implicitWidth: Math.min(host.screenRect.width * 0.9, cardWidth * 3.2)
    implicitHeight: cardHeight * 1.3

    function offsetX(d) {
        const near = Math.min(Math.abs(d), 1);
        const far = Math.max(Math.abs(d) - 1, 0);
        return Math.sign(d) * (near * cardWidth * 0.62 + far * cardWidth * 0.22);
    }

    Repeater {
        model: view.count > 0 ? 2 * view.cells + 1 : 0

        delegate: Card {
            id: card
            required property int index
            readonly property int k: Math.floor(view.host.position) - view.cells + index
            readonly property real d: k - view.host.position
            readonly property real side: Common.clamp(d, -1, 1)

            item: Common.itemAt(view.host.items, k, view.host.wrap)
            selected: Math.abs(d) < 0.5
            width: view.cardWidth
            height: view.cardHeight
            x: (view.width - width) / 2 + view.offsetX(d)
            y: (view.height - height) / 2
            z: -Math.abs(d)
            scale: 1 - 0.18 * Math.min(1, Math.abs(d))
            opacity: Common.edgeOpacity(d, view.count, view.maxVisible, view.host.wrap)
            visible: item !== null && opacity > 0.01
            transform: Rotation {
                origin.x: card.width / 2
                origin.y: card.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: -55 * card.side
            }
        }
    }
}
EOF
}

qml_view_flipswitch() {
  cat <<'EOF'
import QtQuick
import "../common.js" as Common
import "parts"

// Previews stacked at an angle; the selection is in front, the gesture flips through.
Item {
    id: view

    required property QtObject host
    readonly property int count: host.items.length
    readonly property int depth: 6
    readonly property real cardWidth: Math.min(480, host.screenRect.width * 0.3)
    readonly property real cardHeight: cardWidth * 0.65

    implicitWidth: cardWidth * 1.9
    implicitHeight: cardHeight * 1.9

    Repeater {
        model: view.count > 0 ? view.depth + 2 : 0

        delegate: Card {
            id: card
            required property int index
            readonly property int k: Math.floor(view.host.position) - 1 + index
            readonly property real d: k - view.host.position
            // With wrapping, items further back than the list is long would repeat.
            readonly property real repeatFade: view.host.wrap ? Common.clamp((view.count - 0.5 - d) / 0.5, 0, 1) : 1

            item: Common.itemAt(view.host.items, k, view.host.wrap)
            selected: Math.abs(d) < 0.5
            width: view.cardWidth
            height: view.cardHeight
            x: view.width * 0.3 - width / 2 + d * view.cardWidth * 0.14
            y: view.height * 0.62 - height / 2 - d * view.cardHeight * 0.12 + Math.max(0, -d) * view.cardHeight * 0.6
            z: -d
            scale: 1 - d * 0.07
            opacity: Math.min(Common.clamp(1 + d * 1.5, 0, 1), Common.clamp((view.depth - 0.5 - d) / 0.5, 0, 1), repeatFade)
            visible: item !== null && opacity > 0.01
            transform: Rotation {
                origin.x: card.width / 2
                origin.y: card.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: -25
            }
        }
    }
}
EOF
}

# ═══ 15 Main ═════════════════════════════════════════════════════════════════

app_cleanup() {
  local path
  if $TUI_ACTIVE; then tui_leave; fi
  for path in "${CLEANUP_PATHS[@]}"; do rm -rf -- "$path"; done
}

# Language: --lang, then the Language setting, then the environment.
init_language() {
  local option=$1 configured=""
  if [[ -n $option ]]; then
    [[ $option == de || $option == en ]] || { UI_LANG=en; die "$EXIT_USAGE" "$(msg err.lang "$option")"; }
    UI_LANG=$option
    return 0
  fi
  if command -v kreadconfig6 >/dev/null; then configured=$(cfg_read Language auto); fi
  UI_LANG=$(lang_resolve "$configured")
}

dispatch() {
  local command=${1:-}
  (($#)) && shift
  case $command in
    "") if [[ -t 0 && -t 1 ]]; then tui_run; else cmd_help; fi ;;
    -h | --help | help) cmd_help "$@" ;;
    -V | --version | version) cmd_version ;;
    install | update) cmd_install ;;
    uninstall | --uninstall) cmd_uninstall "$@" ;;
    status) cmd_status ;;
    doctor) cmd_doctor ;;
    list) env_require_commands && cmd_list "$@" ;;
    get) env_require_commands && cmd_get "$@" ;;
    set | --set) env_require_commands && cmd_set "$@" ;;
    reset) env_require_commands && cmd_reset "$@" ;;
    gesture) env_require_commands && cmd_gesture "$@" ;;
    *) die "$EXIT_USAGE" "$(msg err.unknown_command "$command")" ;;
  esac
}

main() {
  local lang="" no_color=false
  local -a args=()
  while (($#)); do
    case $1 in
      --lang)
        (($# >= 2)) || die "$EXIT_USAGE" "$(msg err.missing_args --lang)"
        lang=$2
        shift 2
        ;;
      --lang=*) lang=${1#*=}; shift ;;
      --no-color) no_color=true; shift ;;
      *) args+=("$1"); shift ;;
    esac
  done
  ((BASH_VERSINFO[0] >= 5)) || die "$EXIT_RUNTIME" "$(msg err.bash)"
  term_init_colors "$no_color"
  trap app_cleanup EXIT
  trap 'exit 130' INT TERM
  init_language "$lang"
  term_ensure_utf8
  case ${args[0]:-} in
    -h | --help | help | -V | --version | version) ;;
    *) env_require_user ;;
  esac
  dispatch "${args[@]}"
}

main "$@"
