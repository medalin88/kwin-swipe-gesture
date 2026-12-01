# KWin-API: geprüfte Fakten

Quelle: `https://invent.kde.org/plasma/kwin`, Commit `63ea98b` (2026-12-01).
Bevor du dich auf etwas verlässt, das hier nicht steht, im Quellcode nachsehen und hier
ergänzen.

## Gesten (`src/scripting/gesturehandler.{h,cpp}`, `src/gestures.{h,cpp}`)

- `SwipeGestureHandler { direction; fingerCount; deviceType; progress }` mit den Signalen
  `activated()` und `cancelled()`. Enums: `Direction.{Invalid,Down,Left,Up,Right}`,
  `Device.{Touchpad,Touchscreen}`.
- `PinchGestureHandler` ist analog aufgebaut (`direction` Expanding/Contracting).
- Die Registrierung geschieht **einmal in `componentComplete()`**. Spätere Änderungen von
  `fingerCount` oder `direction` lösen nur das `…Changed`-Signal aus und registrieren nicht
  neu. Für andere Gesten muss man neu laden oder neue Handler-Objekte erzeugen.
- `progress = min(|delta| / 200, 1)` (`s_minimumDelta = 200`). Nach 200 Einheiten kommen
  keine neuen Werte mehr.
- Ende: `triggered()` → `activated` bei Strecke ≥ 200, sonst `cancelled`.
- Die Achse rastet ab 5 Einheiten ein. Beim Richtungswechsel auf derselben Achse wird die
  alte Geste abgebrochen und die neue sofort gestartet, **synchron** im selben Update.
- **Alle** registrierten Gesten mit passender Fingerzahl und Achse laufen gleichzeitig.
  Exklusivität gibt es nicht.
- Eingebaute Gesten (`src/virtualdesktops.cpp:811-828`):
  Touchpad 3 und 4 Finger links/rechts = Arbeitsfläche wechseln (nur wenn das Raster
  breiter als 1 ist), Touchpad 3 Finger hoch/runter = Arbeitsfläche in der Reihe (nur bei
  mehreren Zeilen), Touchscreen 3 Finger links/rechts = Arbeitsfläche.
- Übersicht (`src/plugins/overview/overvieweffect.cpp:36-46`): Touchpad 4 Finger hoch
  (Übersicht) und runter (Raster), Touchscreen 3 Finger hoch/runter.
- Sperrbildschirm: `LockScreenFilter` steht vor `GlobalShortcutFilter` und fängt
  Swipe-Events ab (`src/input.cpp`).

## Workspace (`src/scripting/workspace_wrapper.h`)

- `activeWindow` (rw), `stackingOrder`, `currentDesktop` (rw), `desktops`,
  `currentActivity` (rw, string), `activities` (string-Liste, nur IDs),
  `activeScreen.geometry`
- Signale: `windowActivated`, `windowRemoved`, `currentDesktopChanged`,
  `currentActivityChanged(id)`, `activitiesChanged(id)`
- `isEffectActive(pluginId)`

## Sonstiges

- `KWinComponents.WindowThumbnail` hat `client` (Window) oder `wId` (QUuid)
  (`windowthumbnailitem.h:78-83`).
- `KWinComponents.DBusCall { service; path; dbusInterface; method; arguments }` mit `call()`,
  `finished(returnValue)` und `failed()`. Damit lassen sich Namen und Icons der Aktivitäten
  bei `org.kde.ActivityManager` holen.
- `KWin.readConfig(key, default)` liest `kwinrc` `[Script-<pluginId>]`
  (`scripting.cpp:121`, `:613`).
- Hauptdatei fest: `contents/ui/main.qml` (QML) bzw. `contents/code/main.js` (JS)
  (`scripting.cpp:723`).
- Alle deklarativen Skripte teilen sich **eine** `QQmlEngine`. Kompilierte Komponenten
  bleiben bis zum Neustart von KWin nach URL im Cache.
- `Scripting::start` läuft auch bei `Workspace::configChanged`, also bei
  `org.kde.KWin.reconfigure`. Dabei werden aktivierte, noch nicht geladene Skripte geladen.
- D-Bus: `/Scripting org.kde.kwin.Scripting` mit `isScriptLoaded(s)`, `unloadScript(s)`,
  `loadScript`, `loadDeclarativeScript`, `start`.

## Qt-Verhalten, das das Skript betrifft

- Ein `Window`, das als Kind eines `Item` deklariert ist, wird in Qt 6 in dieses Item
  eingebettet. Hat das Item kein Fenster, wird das `Window` nie sichtbar. Overlay-Fenster
  müssen deshalb Wurzel einer Komponente sein oder von einem `Instantiator` erzeugt werden.
  Nachgestellt mit Qt 6.12 (PySide6) im QML-Test.
- `Text` hat standardmäßig `textFormat: Text.AutoText` und rendert damit HTML in fremden
  Titeln. Immer `Text.PlainText` setzen.
- `Kirigami.Icon` lädt auch URLs. Fremde Icon-Namen deshalb vorher prüfen (siehe
  `sources/activities.qml`, `safeIcon`).
- `Workspace.screenCaptureActive` existiert (`workspace_wrapper.h:163`). Es könnte künftig
  Titel bei Bildschirmfreigabe ausblenden (S-07).
