import QtQuick
QtObject {
    property string caption
    property string icon
    property color tint: "steelblue"
    property bool deleted: false
    property bool normalWindow: true
    property bool wantsInput: true
    property bool skipSwitcher: false
    property bool onAllDesktops: true
    property var desktops: []
    property var activities: []
    property string internalId: caption
}
