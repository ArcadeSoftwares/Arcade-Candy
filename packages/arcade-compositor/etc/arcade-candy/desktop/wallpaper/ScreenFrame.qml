import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// 1. Top Bar & Bottom Edge declared BEFORE Left/Right strips so they span full screen width (0..width) with zero side gap!
Scope {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary

    PanelWindow {
        id: bottomBorderWindow
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Auto
        implicitHeight: 11
        anchors { bottom: true; left: true; right: true }

        Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            height: 8
            color: shellRoot.themeSurfaceSolid
        }
    }
    PanelWindow {
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Auto
        implicitWidth: 11
        anchors { top: true; bottom: true; left: true }

        Rectangle {
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
            width: 8
            color: shellRoot.themeSurfaceSolid
        }
    }
    PanelWindow {
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Auto
        implicitWidth: 11
        anchors { top: true; bottom: true; right: true }

        Rectangle {
            anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
            width: 8
            color: shellRoot.themeSurfaceSolid
        }
    }

    // Tiny 18x18 CornerFillets at the 4 screen corners (no full-screen overlay)
    PanelWindow {
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        anchors { top: true; left: true }
        margins.top: 31
        margins.left: 8
        implicitWidth: 18
        implicitHeight: 18
        CornerFillet { fillColor: shellRoot.themeSurfaceSolid; anchors.fill: parent; filletSize: 18; rotation: 0 }
    }
    PanelWindow {
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        anchors { top: true; right: true }
        margins.top: 31
        margins.right: 8
        implicitWidth: 18
        implicitHeight: 18
        CornerFillet { fillColor: shellRoot.themeSurfaceSolid; anchors.fill: parent; filletSize: 18; rotation: 90 }
    }
    PanelWindow {
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        anchors { bottom: true; right: true }
        margins.bottom: 8
        margins.right: 8
        implicitWidth: 18
        implicitHeight: 18
        CornerFillet { fillColor: shellRoot.themeSurfaceSolid; anchors.fill: parent; filletSize: 18; rotation: 180 }
    }
    PanelWindow {
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        anchors { bottom: true; left: true }
        margins.bottom: 8
        margins.left: 8
        implicitWidth: 18
        implicitHeight: 18
        CornerFillet { fillColor: shellRoot.themeSurfaceSolid; anchors.fill: parent; filletSize: 18; rotation: 270 }
    }

}
