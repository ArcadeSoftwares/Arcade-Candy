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

    // Single zero-input overlay for all 4 CornerFillets (replaces 4 separate GL windows)
    PanelWindow {
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        anchors { top: true; bottom: true; left: true; right: true }

        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors { top: parent.top; left: parent.left; topMargin: 31; leftMargin: 8 }
            filletSize: 18
            rotation: 0
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors { top: parent.top; right: parent.right; topMargin: 31; rightMargin: 8 }
            filletSize: 18
            rotation: 90
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors { bottom: parent.bottom; right: parent.right; bottomMargin: 8; rightMargin: 8 }
            filletSize: 18
            rotation: 180
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors { bottom: parent.bottom; left: parent.left; bottomMargin: 8; leftMargin: 8 }
            filletSize: 18
            rotation: 270
        }
    }

}
