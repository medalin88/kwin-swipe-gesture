import QtQuick
Rectangle {
    property var client
    property var wId
    color: client ? client.tint : "black"
    Text { anchors.centerIn: parent; text: parent.client ? parent.client.caption : ""; color: "white"; font.pixelSize: 14 }
}
