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

    readonly property var _pathMap: ({
        "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 16 L12 12 M12 8 L12.01 8": "about",
        "M12 16 L12 12 M12 8 L12.01 8 M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z": "info",
        "M12 15 A3 3 0 1 0 12 9 A3 3 0 1 0 12 15 M19.4 15 A1.65 1.65 0 0 0 19.73 16.82 L19.79 16.88 A2 2 0 1 1 16.96 19.71 L16.9 19.65 A1.65 1.65 0 0 0 15.08 19.32 A1.65 1.65 0 0 0 14.08 20.82 L14.08 21 A2 2 0 1 1 10.08 21 L10.08 20.91 A1.65 1.65 0 0 0 9 19.4 A1.65 1.65 0 0 0 7.18 19.73 L7.12 19.79 A2 2 0 1 1 4.29 16.96 L4.35 16.9 A1.65 1.65 0 0 0 4.68 15.08 A1.65 1.65 0 0 0 3.18 14.08 L3 14.08 A2 2 0 1 1 3 10.08 L3.09 10.08 A1.65 1.65 0 0 0 4.6 9 A1.65 1.65 0 0 0 4.27 7.18 L4.21 7.12 A2 2 0 1 1 7.04 4.29 L7.1 4.35 A1.65 1.65 0 0 0 8.92 4.68 A1.65 1.65 0 0 0 9.92 3.18 L9.92 3 A2 2 0 1 1 13.92 3 L13.92 3.09 A1.65 1.65 0 0 0 15 4.6 A1.65 1.65 0 0 0 16.82 4.27 L16.88 4.21 A2 2 0 1 1 19.71 7.04 L19.65 7.1 A1.65 1.65 0 0 0 19.32 8.92 A1.65 1.65 0 0 0 20.82 9.92 L21 9.92 A2 2 0 1 1 21 13.92 L20.91 13.92 A1.65 1.65 0 0 0 19.4 15 Z": "settings",
        "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12": "power",
        "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10": "restart",
        "M21 12.79 A9 9 0 1 1 11.21 3 A7 7 0 0 0 21 12.79 Z": "sleep",
        "M6 11 L18 11 L18 20 L6 20 Z M8 11 L8 7 A4 4 0 0 1 16 7 L16 11": "lock",
        "M 6 11 L 18 11 L 18 20 L 6 20 Z M 8 11 L 8 7 A 4 4 0 0 1 16 7 L 16 11": "lock",
        "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12": "logout",
        "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19": "install",
        "M5 12.55 A11 11 0 0 1 19 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20": "wifi",
        "M5 12.55 A11 11 0 0 1 19 12.55 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20": "wifi",
        "M1 1 L23 23 M16.72 11.06 A10.94 10.94 0 0 1 19 12.55 M5 12.55 A10.94 10.94 0 0 1 10.17 10.7 M10.71 5.05 A16 16 0 0 1 22.58 9 M1.42 9 A15.91 15.91 0 0 1 6.17 6.3 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20": "wifi-off",
        "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5": "bluetooth",
        "M6.5 6.5 L17.5 17.5 L12 22 L12 2 L17.5 6.5 L6.5 17.5": "bluetooth",
        "M18 8 A6 6 0 0 0 6 8 C6 15 3 17 3 17 L21 17 C21 17 18 15 18 8 M13.73 21 A2 2 0 0 1 10.27 21": "bell",
        "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54 M19.07 4.93 A10 10 0 0 1 19.07 19.07": "volume",
        "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.5 8.5 A5 5 0 0 1 15.5 15.5": "volume",
        "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15": "volume-mute",
        "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 Z M12 1 L12 3 M12 21 L12 23 M4.22 4.22 L5.64 5.64 M18.36 18.36 L19.78 19.78 M1 12 L3 12 M21 12 L23 12 M4.22 19.78 L5.64 18.36 M18.36 5.64 L19.78 4.22": "brightness",
        "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 M12 2 L12 4 M12 20 L12 22 M4.93 4.93 L6.34 6.34 M17.66 17.66 L19.07 19.07 M2 12 L4 12 M20 12 L22 12 M4.93 19.07 L6.34 17.66 M17.66 6.34 L19.07 4.93": "brightness",
        "M12 4 L5 12 L9 12 L9 18 L15 18 L15 12 L19 12 Z M6 20 L18 20": "capslock",
        "M20 21 L20 19 A4 4 0 0 0 16 15 L8 15 A4 4 0 0 0 4 19 L4 21 M12 11 A4 4 0 1 0 12 3 A4 4 0 1 0 12 11 Z": "user",
        "M11 3 A8 8 0 1 0 11 19 A8 8 0 1 0 11 3 M21 21 L16.65 16.65": "search",
        "M18 6 L6 18 M6 6 L18 18": "close",
        "M12 5 L12 19 M5 12 L19 12": "plus",
        "M4 4 L10 4 L10 10 L4 10 Z M14 4 L20 4 L20 10 L14 10 Z M4 14 L10 14 L10 20 L4 20 Z M14 14 L20 14 L20 20 L14 20 Z": "grid",
        "M3 6 L21 6 M8 6 L8 4 L16 4 L16 6 M19 6 L18 20 L6 20 L5 6": "trash",
        "M22 19 A2 2 0 0 1 20 21 L4 21 A2 2 0 0 1 2 19 L2 5 A2 2 0 0 1 4 3 L9 3 L11 6 L20 6 A2 2 0 0 1 22 8 Z M12 11 L12 17 M9 14 L15 14": "folder",
        "M4 17 L10 11 L4 5 M12 19 L20 19": "terminal",
        "M21 19 L3 19 L3 5 L21 5 Z M3 15 L8 10 L13 15 M14 14 L17 11 L21 15": "wallpaper",
        "M4 5 L20 5 L20 19 L4 19 Z M8.5 10 A1.5 1.5 0 1 0 8.5 10.01 M20 15 L15 10 L6 19": "wallpaper",
        "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 6 L12 12 L16 14": "clock",
        "M3 4 L21 4 L21 20 L3 20 Z M3 10 L21 10 M8 2 L8 6 M16 2 L16 6": "calendar",
        "M9 18 L9 5 L21 3 L21 16 M9 18 A3 3 0 1 1 3 18 A3 3 0 1 1 9 18": "music",
        "M19 20 L9 12 L19 4 Z M5 19 L5 5": "media-prev",
        "M5 4 L15 12 L5 20 Z M19 5 L19 19": "media-next",
        "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 12 L16 8": "performance",
        "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z": "palette",
        "M12 2 A6 6 0 0 0 6 8 L6 16 A6 6 0 0 0 18 16 L18 8 A6 6 0 0 0 12 2 Z M12 6 L12 10": "mouse",
        "M2 4 L22 4 L22 17 L2 17 Z M8 21 L16 21 M12 17 L12 21": "display",
        "M4 5 L20 5 L20 19 L4 19 Z M4 15 L20 15": "dock",
        "M5 3 L19 12 L5 21 Z": "play",
        "M12 20 L21 20 M16.5 3.5 A2.1 2.1 0 0 1 19.5 6.5 L7 19 L3 20 L4 16 Z": "edit",
        "M1 12 S5 4 12 4 S23 12 23 12 S19 20 12 20 S1 12 1 12 Z M12 9 A3 3 0 1 0 12 15 A3 3 0 1 0 12 9": "eye",
        "M5 12 L19 12 M13 6 L19 12 L13 18": "arrow-right",
        "M15 18 L9 12 L15 6": "chevron-left",
        "M9 6 L15 12 L9 18": "chevron-right",
        "M9 18 L15 12 L9 6": "chevron-right",
        "M6 14 L12 8 L18 14": "chevron-up",
        "M6 15 L12 9 L18 15": "chevron-up",
        "M6 9 L12 15 L18 9": "chevron-down",
        "M10 13 A5 5 0 0 0 17.54 13.54 L20.54 10.54 A5 5 0 0 0 13.47 3.47 L11.75 5.18 M14 11 A5 5 0 0 0 6.46 10.46 L3.46 13.46 A5 5 0 0 0 10.53 20.53 L12.24 18.82": "pair"
    })
    readonly property string resolvedName: iconName !== "" ? iconName : (_pathMap[svgPath.trim()] || "")

    width: iconSize
    height: iconSize

    // 1. Custom high-quality PNG override (full color, no tint)
    Image {
        id: pngImg
        anchors.fill: parent
        source: vIcon.resolvedName ? Qt.resolvedUrl("../system_icons/" + vIcon.resolvedName + ".png") : ""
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
        source: (vIcon.resolvedName && pngImg.status !== Image.Ready)
            ? Qt.resolvedUrl("../system_icons/" + vIcon.resolvedName + ".svg")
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
