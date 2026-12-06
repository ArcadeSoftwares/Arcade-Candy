import QtQuick
import QtQuick.Shapes

// Concave corner fillet rendered as lightweight Shape (zero Canvas FBO allocation)
Item {
    id: filletItem
    property real filletSize: 16
    property color fillColor: "#14161D"
    width: filletSize
    height: filletSize

    Shape {
        width: 16
        height: 16
        scale: filletItem.filletSize / 16.0
        transformOrigin: Item.TopLeft
        antialiasing: true

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: filletItem.fillColor
            PathSvg { path: "M 0 0 L 16 0 A 16 16 0 0 0 0 16 Z" }
        }
    }
}
