import QtQuick
Rectangle {
    property var source
    radius: width * 0.22
    color: Qt.hsla((String(source).split("").reduce((a, c) => a + c.charCodeAt(0), 0) % 360) / 360, 0.55, 0.5, 1)
    Text { anchors.centerIn: parent; text: String(parent.source).slice(0, 2).toUpperCase(); color: "white"; font.pixelSize: parent.height * 0.35; font.bold: true }
}
