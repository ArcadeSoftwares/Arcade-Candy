import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: vIcon
    property string iconName: ""
    property string svgPath: ""
    property real iconSize: 18
    property color strokeColor: "#FFFFFF"
    property color fillColor: "transparent"
    property real strokeWidth: 1.85
    property bool tintSvg: true

    width: iconSize
    height: iconSize

    // 1. Custom high-quality PNG override (full color, no tint)
    Image {
        id: pngImg
        anchors.fill: parent
        source: vIcon.iconName ? Qt.resolvedUrl("../system_icons/" + vIcon.iconName + ".png") : ""
        sourceSize.width: Math.max(24, Math.round(vIcon.iconSize * 2))
        sourceSize.height: Math.max(24, Math.round(vIcon.iconSize * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        visible: status === Image.Ready
    }

    // 2. SVG file from system_icons/ (tinted to match theme unless tintSvg is false)
    Image {
        id: svgImg
        anchors.fill: parent
        source: (vIcon.iconName && pngImg.status !== Image.Ready)
            ? Qt.resolvedUrl("../system_icons/" + vIcon.iconName + ".svg")
            : ""
        sourceSize.width: Math.max(24, Math.round(vIcon.iconSize * 2))
        sourceSize.height: Math.max(24, Math.round(vIcon.iconSize * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        visible: status === Image.Ready && pngImg.status !== Image.Ready && !vIcon.tintSvg
    }

    MultiEffect {
        anchors.fill: svgImg
        source: svgImg
        visible: svgImg.status === Image.Ready && pngImg.status !== Image.Ready && vIcon.tintSvg
        colorization: 1.0
        colorizationColor: vIcon.strokeColor
    }

    // 3. Fallback inline Shape when no system_icons file is matched
    Shape {
        width: 24
        height: 24
        scale: vIcon.iconSize / 24.0
        transformOrigin: Item.TopLeft
        antialiasing: true
        visible: vIcon.svgPath !== "" && pngImg.status !== Image.Ready && svgImg.status !== Image.Ready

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
