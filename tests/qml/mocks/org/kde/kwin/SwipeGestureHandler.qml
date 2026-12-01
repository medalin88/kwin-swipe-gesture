import QtQuick
import org.kde.kwin
QtObject {
    enum Direction { Invalid, Down, Left, Up, Right }
    enum Device { Touchpad, Touchscreen }
    property int direction
    property int fingerCount
    property int deviceType
    property real progress
    signal activated()
    signal cancelled()
    Component.onCompleted: GestureBus.handlers.push(this)
}
