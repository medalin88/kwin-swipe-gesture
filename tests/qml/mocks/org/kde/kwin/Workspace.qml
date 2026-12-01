pragma Singleton
import QtQuick
QtObject {
    id: ws
    property var activeWindow: null
    property var stackingOrder: []
    property var currentDesktop: ({ id: "d1" })
    property string currentActivity: "a1"
    property var activities: ["a1", "a2", "a3"]
    property var activeScreen: ({ geometry: Qt.rect(0, 0, 1600, 900) })
    property var screenOrder: [activeScreen]
    property var effects: ({})
    signal windowActivated(var window)
    signal windowRemoved(var window)
    function isEffectActive(id) { return !!effects[id]; }
    onActiveWindowChanged: windowActivated(activeWindow)
}
