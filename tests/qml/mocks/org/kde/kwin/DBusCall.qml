import QtQuick
QtObject {
    property string service
    property string path
    property string dbusInterface
    property string method
    property var arguments: []
    signal finished(var returnValue)
    signal failed()
    function call() {
        const id = this.arguments[0];
        const names = { "a1": "Arbeit", "a2": "Privat", "a3": "Spiele" };
        const icons = { "a1": "folder-blue", "a2": "user-home", "a3": "applications-games" };
        const value = method === "ActivityName" ? names[id] : icons[id];
        Qt.callLater(() => finished([value]));
    }
}
