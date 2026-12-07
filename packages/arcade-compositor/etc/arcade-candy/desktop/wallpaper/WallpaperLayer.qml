import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// 0. Native Circular-Reveal Desktop Wallpaper Layer (new wallpaper grows in a circle over old)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    screen: targetScreen
    color: shellRoot.themeSurfaceSolid
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    Item {
        id: bgSwitcher
        anchors.fill: parent
        property real revealProgress: 0.0
        property bool initialized: false
        readonly property real maxRadius: Math.hypot(width, height) * 1.15

        Connections {
            target: root
            function onActiveWallpaperChanged() {
                const url = "file://" + shellRoot.activeWallpaper;
                if (!bgSwitcher.initialized) {
                    bgBase.source = url;
                    return;
                }
                if (bgBase.source === url) return;
                bgIncoming.source = url;
                if (bgIncoming.status === Image.Ready)
                    bgSwitcher.startReveal();
            }
        }

        function startReveal() {
            revealAnim.stop();
            revealProgress = 0.0;
            bgRevealEffect.visible = true;
            revealAnim.start();
        }

        NumberAnimation {
            id: revealAnim
            target: bgSwitcher
            property: "revealProgress"
            from: 0.02
            to: 1.0
            duration: 520
            easing.type: Easing.OutCubic
            onFinished: {
                bgBase.source = bgIncoming.source;
                bgIncoming.source = "";
                bgRevealEffect.visible = false;
                bgSwitcher.revealProgress = 0.0;
                if (isPrimary && shellRoot.dynamicTheme)
                    shellRoot.updateAdaptiveTheme(shellRoot.activeWallpaper);
            }
        }

        // Existing wallpaper stays steady underneath
        Image {
            id: bgBase
            anchors.fill: parent
            source: "file://" + shellRoot.activeWallpaper
            sourceSize.width: bgSwitcher.width > 0 ? bgSwitcher.width : 1920
            sourceSize.height: bgSwitcher.height > 0 ? bgSwitcher.height : 1080
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            onStatusChanged: {
                if (status === Image.Ready) {
                    bgSwitcher.initialized = true;
                    if (isPrimary)
                        Quickshell.execDetached(["sh", "-c", "(pkill -x swaybg || killall -q swaybg || kill $(pidof swaybg)) >/dev/null 2>&1 || true"]);
                }
            }
        }

        // Incoming wallpaper rendered offscreen until masked by MultiEffect
        Image {
            id: bgIncoming
            anchors.fill: parent
            sourceSize.width: bgSwitcher.width > 0 ? bgSwitcher.width : 1920
            sourceSize.height: bgSwitcher.height > 0 ? bgSwitcher.height : 1080
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            visible: false
            onStatusChanged: {
                if (status === Image.Ready && bgSwitcher.initialized && source !== bgBase.source)
                    bgSwitcher.startReveal();
            }
        }

        // Quarter-res GPU-scaled circular alpha mask (16x lighter, zero per-frame re-rasterization!)
        Item {
            id: revealMask
            width: Math.max(1, Math.round(bgSwitcher.width / 4))
            height: Math.max(1, Math.round(bgSwitcher.height / 4))
            visible: false
            layer.enabled: bgRevealEffect.visible
            layer.smooth: true

            Rectangle {
                width: 200
                height: 200
                radius: 100
                x: revealMask.width * 0.5 - 100
                y: revealMask.height * 0.86 - 100
                scale: (bgSwitcher.maxRadius / 400.0) * bgSwitcher.revealProgress
                color: "#FFFFFF"
            }
        }

        MultiEffect {
            id: bgRevealEffect
            anchors.fill: parent
            visible: false
            source: bgIncoming
            maskEnabled: true
            maskSource: revealMask
            maskThresholdMin: 0.45
            maskSpreadAtMin: 0.16
        }
    }
}

