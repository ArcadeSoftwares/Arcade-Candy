import QtQuick
import QtQuick.Shapes

Item {
    id: vIcon
    required property string svgPath
    property real iconSize: 18
    property color strokeColor: "#FFFFFF"
    property color fillColor: "transparent"
    property real strokeWidth: 1.85

    width: iconSize
    height: iconSize

    Shape {
        width: 24
        height: 24
        scale: vIcon.iconSize / 24.0
        transformOrigin: Item.TopLeft
        antialiasing: true

        ShapePath {
            strokeColor: vIcon.strokeColor
            fillColor: vIcon.fillColor
            strokeWidth: vIcon.strokeWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: vIcon.svgPath }
        }
    }
}
