import QtQuick
import org.kde.kwin

// Test driver: fake windows, fake swipes, inspection helpers.
Item {
    id: driver
    property var created: []
    property var lastHandler: null
    Component { id: windowComponent; MockWindow {} }

    function setupWindows(names) {
        const icons = ["firefox", "konsole", "dolphin", "kate", "okular", "gimp", "vlc", "spotify", "discord", "krita", "steam", "thunderbird"];
        const list = names.map((name, i) => windowComponent.createObject(driver, {
            caption: name, icon: icons[i % icons.length], tint: Qt.hsla(i / names.length, 0.45, 0.35, 1) }));
        Workspace.stackingOrder = list;
        Workspace.activeWindow = list[list.length - 1];
        created = list;
    }

    function handler(fingers, direction) {
        return GestureBus.handlers.find(h => h.fingerCount === fingers && h.direction === direction) || null;
    }

    function swipe(fingers, travel, horizontal) {
        const back = handler(fingers, horizontal ? SwipeGestureHandler.Direction.Left : SwipeGestureHandler.Direction.Up);
        const fwd = handler(fingers, horizontal ? SwipeGestureHandler.Direction.Right : SwipeGestureHandler.Direction.Down);
        const target = travel < 0 ? back : fwd;
        if (lastHandler && lastHandler !== target) {
            lastHandler.cancelled();
        }
        lastHandler = target;
        let value = Math.min(1, Math.abs(travel) / 200);
        if (target.progress === value) value += 1e-9;
        target.progress = value;
    }

    function release() {
        if (!lastHandler) return;
        if (lastHandler.progress >= 1) lastHandler.activated(); else lastHandler.cancelled();
        lastHandler = null;
    }

    function handlerCount() { return GestureBus.handlers.length; }
    function activeCaption() { return Workspace.activeWindow ? Workspace.activeWindow.caption : ""; }
    function activity() { return Workspace.currentActivity; }
    function removeWindow(index) {
        const w = created[index];
        w.deleted = true;
        Workspace.stackingOrder = Workspace.stackingOrder.filter(x => x !== w);
        Workspace.windowRemoved(w);
    }
}
