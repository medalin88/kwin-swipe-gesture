#!/usr/bin/env bash
# ---------------------------------------------------------------------------
#  3-Finger App-Karussell fuer KDE Plasma 6 (KWin-Skript, keine Zusatzprogramme)
#
#  Bedienung:
#    3 Finger seitlich wischen  -> Karussell mit App-Icons erscheint
#    Finger bewegen             -> die Liste folgt den Fingern, das Icon in der
#                                  Mitte ist ausgewaehlt (groesser, mit Glow)
#    am Ende der Wischstrecke   -> Finger liegen lassen: Liste laeuft weiter,
#                                  Finger etwas zurueck: Liste haelt an
#    loslassen                  -> Wechsel zum Fenster in der Mitte
#
#  Aufruf:
#    bash install.sh                  installieren
#    bash install.sh --set KEY WERT   Einstellung aendern
#    bash install.sh --uninstall      entfernen
#
#  Einstellungen:
#    Sensitivity      1.0    Tempo-Faktor (1.5 = schneller, 0.7 = langsamer)
#    AutoSensitivity  true   Tempo passt sich der Fensteranzahl an
#    Invert           false  Wischrichtung umkehren
# ---------------------------------------------------------------------------
set -euo pipefail

ID="appkarussell"
OLD_IDS="threefingerappswitch threefingerswitcher threefingercarousel"
DIR="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts"

kwin() {   # kwin <pfad> <interface> <methode> [string-argument]
    if [ $# -eq 4 ]; then
        busctl --user call org.kde.KWin "$1" "$2" "$3" s "$4"
    else
        busctl --user call org.kde.KWin "$1" "$2" "$3"
    fi
}
is_loaded() { kwin /Scripting org.kde.kwin.Scripting isScriptLoaded "$1" 2>/dev/null | grep -q true; }
unload()    { kwin /Scripting org.kde.kwin.Scripting unloadScript "$1" >/dev/null 2>&1 || true; }
reconfig()  { kwin /KWin org.kde.KWin reconfigure >/dev/null 2>&1 || true; }

load_and_check() {
    unload "$ID"
    reconfig
    sleep 1
    if is_loaded "$ID"; then
        echo "OK: Skript laeuft."
    else
        echo "KWin hat das Skript nicht geladen. Fehlermeldungen anzeigen mit:"
        echo "  journalctl --user -b | grep -i appkarussell"
    fi
}

case "${1:-}" in
    --uninstall)
        kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" false
        unload "$ID"
        rm -rf "${DIR:?}/$ID"
        reconfig
        echo "Entfernt."
        exit 0
        ;;
    --set)
        [ $# -eq 3 ] || { echo "Aufruf: bash install.sh --set KEY WERT" >&2; exit 1; }
        kwriteconfig6 --file kwinrc --group "Script-$ID" --key "$2" "$3"
        echo "$2 = $3"
        load_and_check
        exit 0
        ;;
    "") ;;
    *)  echo "Unbekannte Option: $1" >&2; exit 1 ;;
esac

# fruehere Versionen entfernen
for old in $OLD_IDS; do
    if [ -d "$DIR/$old" ]; then
        kwriteconfig6 --file kwinrc --group Plugins --key "${old}Enabled" false
        unload "$old"
        rm -rf "${DIR:?}/$old"
        echo "Alte Version '$old' entfernt."
    fi
done

# KWin behaelt eine einmal geladene Skriptdatei bis zum naechsten Anmelden im
# Speicher. Bei einem Update greift die neue Fassung daher erst danach.
update=false
if is_loaded "$ID"; then update=true; fi

mkdir -p "$DIR/$ID/contents/ui"

cat > "$DIR/$ID/metadata.json" <<'EOF'
{
    "KPackageStructure": "KWin/Script",
    "KPlugin": {
        "Authors": [ { "Name": "local" } ],
        "Description": "3 Finger seitlich wischen: App-Karussell, loslassen wechselt zum Fenster in der Mitte",
        "EnabledByDefault": false,
        "Icon": "preferences-desktop-gestures-touch",
        "Id": "appkarussell",
        "License": "MIT",
        "Name": "3-Finger App-Karussell",
        "Version": "5"
    },
    "X-Plasma-API": "declarativescript"
}
EOF

cat > "$DIR/$ID/contents/ui/main.qml" <<'EOF'
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWinComponents

// Das Skript ist ein unsichtbares Overlay-Fenster, das nur waehrend der Geste erscheint.
Window {
    id: root
    visible: false
    color: "transparent"
    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
    readonly property bool _q_showWithoutActivating: true

    // ===== Einstellungen ([Script-appkarussell] in ~/.config/kwinrc)
    readonly property real sensitivity: Math.max(0.2, Number(KWin.readConfig("Sensitivity", 1.0)) || 1.0)
    readonly property bool autoSensitivity: String(KWin.readConfig("AutoSensitivity", "true")) !== "false"
    readonly property bool invert: String(KWin.readConfig("Invert", "false")) === "true"

    // ===== Gesten
    // KWin meldet einem Skript pro Wischvorgang hoechstens diese Strecke; danach
    // kommen keine Bewegungsdaten mehr (Fortschritt bleibt bei 100 %).
    readonly property real maxTravel: 200
    readonly property real baseStep: 60            // Strecke pro Fenster bei wenigen Fenstern

    // ===== Zustand
    property var mru: []          // alle Fenster, zuletzt benutzte zuerst
    property var items: []        // Fenster im Karussell (waehrend der Geste fest)
    property bool tracking: false
    property real step: baseStep  // Gestenstrecke pro Fenster
    property real fingerPos: 0    // Position aus der Fingerbewegung (in Fenstern)
    property real autoOffset: 0   // zusaetzlich durch automatisches Weiterlaufen
    property int edgeDir: 0       // -1/+1 solange die Finger am Ende der Strecke sind
    property real edgeStart: 0
    property real pos: 0          // aktuelle Position: 0 = Startfenster
    property int endEvents: 0
    property bool movedAfterEnd: false
    property rect screenRect: Qt.rect(0, 0, 1920, 1080)

    // ===== Darstellung: Masse
    readonly property int count: items.length
    readonly property real shown: detent(pos)        // angezeigte Position
    readonly property var focused: windowAt(Math.round(shown))
    readonly property bool fits: count <= 9          // alle Fenster passen ins Band
    readonly property real half: fits ? count / 2 : 4
    readonly property int cells: Math.ceil(half) + 1
    readonly property int iconSize: Math.max(56, Math.min(88, Math.round(screenRect.height * 0.065)))
    readonly property real focusScale: 1.45
    readonly property real spacing: iconSize * 1.5
    readonly property int reelHeight: Math.round(iconSize * focusScale * 1.6)
    readonly property int pad: 18

    width: Math.max(320, Math.round(2 * Math.max(half, 0.5) * spacing + iconSize * focusScale + 20)) + 2 * pad
    height: pad + reelHeight + Math.ceil(captionMetrics.height * 1.4) + pad
    x: screenRect.x + Math.round((screenRect.width - width) / 2)
    y: screenRect.y + Math.round((screenRect.height - height) / 2)

    FontMetrics { id: captionMetrics }

    // ===== Hilfsfunktionen
    function windowAt(k) {
        const n = root.items.length;
        return n > 0 ? root.items[((k % n) + n) % n] : null;
    }

    // leichtes Einrasten: in der Naehe eines Icons bewegt sich die Liste langsamer
    function detent(p) {
        const k = Math.floor(p);
        const f = p - k;
        return k + f - 0.55 * Math.sin(2 * Math.PI * f) / (2 * Math.PI);
    }

    // Icons am Rand weich ein-/ausblenden; jedes Fenster erscheint nur einmal
    function edgeOpacity(d) {
        const clamp = v => Math.max(0, Math.min(1, v));
        if (root.fits) {
            return d < 0 ? clamp((d + root.half) / 0.5) : clamp((root.half + 0.5 - d) / 0.5);
        }
        return clamp((root.half + 0.5 - Math.abs(d)) / 0.5);
    }

    function contains(list, pred) {
        for (let i = 0; i < list.length; ++i) {
            if (pred(list[i])) {
                return true;
            }
        }
        return false;
    }

    // wie Alt+Tab: normale Fenster der aktuellen Arbeitsflaeche und Aktivitaet
    function eligible(w) {
        const ws = KWinComponents.Workspace;
        if (!w || w.deleted || !w.normalWindow || !w.wantsInput || w.skipSwitcher) {
            return false;
        }
        if (!w.onAllDesktops && !contains(w.desktops, d => ws.currentDesktop && d.id === ws.currentDesktop.id)) {
            return false;
        }
        const act = ws.currentActivity;
        return !act || w.activities.length === 0 || contains(w.activities, a => a === act);
    }

    function touch(w) {            // Fenster an den Anfang der "zuletzt benutzt"-Liste
        if (w) {
            root.mru = [w].concat(root.mru.filter(x => x !== w));
        }
    }

    function buildList() {
        const ws = KWinComponents.Workspace;
        const list = [];
        const add = w => {
            if (eligible(w) && list.indexOf(w) < 0) {
                list.push(w);
            }
        };
        add(ws.activeWindow);
        root.mru.forEach(add);
        const stack = ws.stackingOrder;           // Fenster ohne bisherige Aktivierung
        for (let i = stack.length - 1; i >= 0; --i) {
            add(stack[i]);
        }
        return list;
    }

    Component.onCompleted: {
        const stack = KWinComponents.Workspace.stackingOrder;
        const list = [];
        for (let i = stack.length - 1; i >= 0; --i) {
            list.push(stack[i]);
        }
        root.mru = list;
        touch(KWinComponents.Workspace.activeWindow);
    }

    Connections {
        target: KWinComponents.Workspace
        function onWindowActivated(window) {
            if (root.tracking) {
                root.abort();          // jemand anderes hat ein Fenster aktiviert
            }
            root.touch(window);
        }
        function onWindowRemoved(window) {
            root.mru = root.mru.filter(w => w !== window);
            if (root.items.indexOf(window) >= 0) {
                root.items = root.items.filter(w => w !== window);
                if (root.items.length === 0) {
                    root.abort();
                }
            }
        }
        function onCurrentDesktopChanged() {
            if (root.tracking) {
                root.abort();
            }
        }
    }

    // ===== Ablauf einer Geste
    function begin() {
        const ws = KWinComponents.Workspace;
        if (ws.isEffectActive("overview")) {
            return false;
        }
        const list = buildList();
        if (list.length === 0) {
            return false;
        }
        root.items = list;

        // Tempo: jedes Fenster soll innerhalb der Strecke erreichbar sein,
        // die eine Haelfte links herum, die andere rechts herum.
        const reach = Math.max(1, Math.ceil((list.length - 1) / 2));
        const autoStep = Math.min(root.baseStep, root.maxTravel / (reach + 0.35));
        root.step = (root.autoSensitivity ? autoStep : root.baseStep) / root.sensitivity;

        const g = ws.activeScreen.geometry;
        root.screenRect = Qt.rect(g.x, g.y, g.width, g.height);
        root.fingerPos = 0;
        root.autoOffset = 0;
        root.pos = 0;
        root.edgeDir = 0;
        root.endEvents = 0;
        root.tracking = true;
        watchdog.restart();
        hideTimer.stop();
        root.visible = true;
        content.opacity = 1;
        return true;
    }

    function onSwipe(dx) {         // dx: Fingerweg seit Beginn (links negativ)
        root.movedAfterEnd = true;
        if (!root.tracking && (Math.abs(dx) < 6 || !begin())) {
            return;
        }
        watchdog.restart();
        const n = root.items.length;
        root.fingerPos = n > 1 ? (-dx / root.step) * (root.invert ? -1 : 1) : 0;

        // am Ende der Strecke: automatisch weiterlaufen, solange die Finger dort bleiben
        if (n > 1 && Math.abs(dx) >= root.maxTravel - 0.5) {
            if (root.edgeDir === 0) {
                root.edgeDir = root.fingerPos > 0 ? 1 : -1;
                root.edgeStart = Date.now();
                edgeTimer.start();
            }
        } else {
            root.edgeDir = 0;
            edgeTimer.stop();
        }
        root.pos = root.autoOffset + root.fingerPos;
    }

    // KWin meldet ein Ende auch dann, wenn die Finger ueber den Startpunkt
    // hinweg die Richtung wechseln; dann folgt sofort weitere Bewegung.
    // Echtes Loslassen = genau ein Ende-Ereignis ohne nachfolgende Bewegung.
    function onSwipeEnd() {
        if (!root.tracking) {
            return;
        }
        root.endEvents += 1;
        root.movedAfterEnd = false;
        if (root.endEvents === 1) {
            Qt.callLater(root.checkEnd);
        }
    }

    function checkEnd() {
        const released = root.endEvents === 1 && !root.movedAfterEnd;
        root.endEvents = 0;
        if (released && root.tracking) {
            finish();
        }
    }

    function finish() {
        root.tracking = false;
        edgeTimer.stop();
        watchdog.stop();
        const target = Math.round(root.pos);
        const w = windowAt(target);
        root.pos = target;
        hide();
        if (w && !w.deleted && w !== KWinComponents.Workspace.activeWindow) {
            KWinComponents.Workspace.activeWindow = w;
        }
    }

    function abort() {
        root.tracking = false;
        edgeTimer.stop();
        watchdog.stop();
        hide();
    }

    function hide() {
        content.opacity = 0;
        hideTimer.restart();
    }

    Timer {                        // automatisches Weiterlaufen am Ende der Strecke
        id: edgeTimer
        interval: 16
        repeat: true
        onTriggered: {
            const held = (Date.now() - root.edgeStart) / 1000 - 0.25;
            if (held > 0) {
                const speed = 2.5 + 2.5 * Math.min(1, held / 1.2);    // Fenster pro Sekunde
                root.autoOffset += root.edgeDir * speed * interval / 1000;
                root.pos = root.autoOffset + root.fingerPos;
            }
        }
    }

    Timer {                        // Fenster nach dem Ausblenden verstecken
        id: hideTimer
        interval: 160
        onTriggered: {
            root.visible = false;
            root.items = [];
        }
    }

    Timer {                        // Sicherheitsnetz, falls KWin kein Ende meldet
        id: watchdog
        interval: 15000
        onTriggered: root.abort()
    }

    // ===== Darstellung
    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        Rectangle {                // Hintergrund
            anchors.fill: parent
            radius: 26
            color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                           Kirigami.Theme.backgroundColor.b, 0.9)
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                  Kirigami.Theme.textColor.b, 0.15)
        }

        Item {                     // Band mit den Icons; die Mitte ist die Auswahl
            id: reel
            x: root.pad
            y: root.pad
            width: parent.width - 2 * root.pad
            height: root.reelHeight

            Repeater {
                model: root.count > 0 ? 2 * root.cells + 1 : 0

                delegate: Item {
                    id: cell
                    required property int index
                    readonly property int k: Math.floor(root.shown) - root.cells + index
                    readonly property real d: k - root.shown              // Abstand zur Mitte
                    readonly property real nearness: Math.max(0, 1 - Math.abs(d))
                    readonly property var win: root.windowAt(k)

                    width: root.iconSize
                    height: root.iconSize
                    x: (reel.width - width) / 2 + d * root.spacing
                    y: (reel.height - height) / 2
                    z: nearness
                    scale: 1 + (root.focusScale - 1) * nearness
                    opacity: root.edgeOpacity(d) * (0.7 + 0.3 * nearness)
                    visible: win !== null && opacity > 0.01

                    Item {         // Glow: weiche Kreise hinter dem Icon
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        opacity: cell.nearness * cell.nearness
                        visible: opacity > 0.01

                        Repeater {
                            model: 12
                            delegate: Rectangle {
                                required property int index
                                anchors.centerIn: parent
                                width: root.iconSize * (1.95 - index * 0.08)
                                height: width
                                radius: width / 2
                                color: index < 7
                                    ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g,
                                              Kirigami.Theme.highlightColor.b, 0.045)
                                    : Qt.rgba(1, 1, 1, 0.07)
                            }
                        }
                    }

                    Kirigami.Icon {
                        anchors.fill: parent
                        source: cell.win ? cell.win.icon : ""
                    }
                }
            }
        }

        Text {                     // Titel des ausgewaehlten Fensters
            x: root.pad
            y: reel.y + reel.height + 4
            width: parent.width - 2 * root.pad
            text: root.focused ? root.focused.caption : ""
            color: Kirigami.Theme.textColor
            font.bold: true
            elide: Text.ElideMiddle
            horizontalAlignment: Text.AlignHCenter
        }
    }

    // ===== Gesten: 3 Finger links/rechts auf dem Touchpad
    KWinComponents.SwipeGestureHandler {
        id: swipeLeft
        direction: KWinComponents.SwipeGestureHandler.Direction.Left
        fingerCount: 3
        deviceType: KWinComponents.SwipeGestureHandler.Device.Touchpad
        onProgressChanged: root.onSwipe(-swipeLeft.progress * root.maxTravel)
        onActivated: root.onSwipeEnd()
        onCancelled: root.onSwipeEnd()
    }
    KWinComponents.SwipeGestureHandler {
        id: swipeRight
        direction: KWinComponents.SwipeGestureHandler.Direction.Right
        fingerCount: 3
        deviceType: KWinComponents.SwipeGestureHandler.Device.Touchpad
        onProgressChanged: root.onSwipe(swipeRight.progress * root.maxTravel)
        onActivated: root.onSwipeEnd()
        onCancelled: root.onSwipeEnd()
    }
}
EOF

kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" true
echo "Installiert nach: $DIR/$ID"
if $update; then
    echo "Update installiert. KWin verwendet die neue Fassung nach dem naechsten Anmelden"
    echo "(einmal ab- und wieder anmelden)."
else
    load_and_check
fi
