import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

// 11. Centered iOS-Style Input Prompt Modal (New Folder / Rename)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && shellRoot.promptModalOpen
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.promptModalOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    onVisibleChanged: {
        if (visible) {
            promptInput.text = shellRoot.promptModalValue;
            promptInput.forceActiveFocus();
            promptInput.selectAll();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#88000000"

        MouseArea {
            anchors.fill: parent
            onClicked: shellRoot.promptModalOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: (shellRoot.promptModalMode === "new_folder" || shellRoot.promptModalMode === "customize_folder") ? 390 : 330
            height: promptCol.implicitHeight + 36
            radius: 24
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            scale: shellRoot.promptModalOpen ? 1.0 : 0.92
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: promptCol
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: shellRoot.promptModalTitle
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                Row {
                    visible: shellRoot.promptModalMode !== "customize_folder"
                    width: parent.width
                    spacing: 12

                    Image {
                        visible: shellRoot.promptModalMode === "new_folder"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: 44
                        source: "file://" + shellRoot.promptModalIcon
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: shellRoot.promptModalMode === "new_folder" ? (parent.width - 56) : parent.width
                        height: 38
                        radius: 12
                        color: shellRoot.themePillBg
                        border.width: 1
                        border.color: promptInput.activeFocus ? shellRoot.themeAccent : shellRoot.themeRim

                        TextInput {
                            id: promptInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: shellRoot.themeTextPrimary
                            selectionColor: shellRoot.themeAccentSoft
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            clip: true

                            function submitPrompt() {
                                const val = promptInput.text.trim();
                                const iconEsc = (shellRoot.promptModalIcon || "/usr/share/icons/ArcadeCandy/folders/blue.png").replace(/'/g, "'\\''");
                                if (shellRoot.promptModalMode === "customize_folder" && shellRoot.promptModalTargetPath) {
                                    const dirEsc = shellRoot.promptModalTargetPath.replace(/'/g, "'\\''");
                                    Quickshell.execDetached(["sh", "-c", "printf '[Desktop Entry]\\nIcon=%s\\n' '" + iconEsc + "' > '" + dirEsc + "/.directory'"]);
                                } else {
                                    if (!val || val.indexOf("/") !== -1) return;
                                    const lowVal = val.toLowerCase();
                                    const list = shellRoot.desktopEntries || [];
                                    for (let i = 0; i < list.length; i++) {
                                        const e = list[i];
                                        if (shellRoot.promptModalMode === "rename" && e.path === shellRoot.promptModalTargetPath) continue;
                                        const base = (e.path.split("/").pop() || "").toLowerCase();
                                        if (base === lowVal || (e.label || "").toLowerCase() === lowVal) {
                                            shellRoot.promptModalOpen = false;
                                            shellRoot.showModal("warning", "Name Already Exists", "An item named \"" + val + "\" already exists on the Desktop. Please choose a different name.");
                                            return;
                                        }
                                    }
                                    const escVal = val.replace(/'/g, "'\\''");
                                    if (shellRoot.promptModalMode === "new_folder") {
                                        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/Desktop/" + escVal + "\" && printf '[Desktop Entry]\\nIcon=%s\\n' '" + iconEsc + "' > \"$HOME/Desktop/" + escVal + "/.directory\""]);
                                    } else if (shellRoot.promptModalMode === "rename" && shellRoot.promptModalTargetPath) {
                                        const oldEsc = shellRoot.promptModalTargetPath.replace(/'/g, "'\\''");
                                        Quickshell.execDetached(["sh", "-c", "p='" + oldEsc + "'; d=$(dirname \"$p\"); mv \"$p\" \"$d/" + escVal + "\""]);
                                    }
                                }
                                shellRoot.promptModalOpen = false;
                                promptRefreshTimer.restart();
                            }

                            Keys.onReturnPressed: submitPrompt()
                            Keys.onEnterPressed: submitPrompt()
                            Keys.onEscapePressed: shellRoot.promptModalOpen = false
                        }
                    }
                }

                // Collapsible "Choose custom icon or color" toggle (matching KDE/desktop dialog)
                Rectangle {
                    visible: shellRoot.promptModalMode === "new_folder"
                    width: parent.width
                    height: 28
                    radius: 8
                    color: togglePickM.containsMouse ? shellRoot.themePillBg : "transparent"

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        spacing: 6

                        VectorIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 12
                            strokeColor: shellRoot.themeTextMuted
                            svgPath: shellRoot.promptFolderPickerExpanded ? "M6 9 L12 15 L18 9" : "M9 6 L15 12 L9 18"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Choose custom icon or color"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: togglePickM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shellRoot.promptFolderPickerExpanded = !shellRoot.promptFolderPickerExpanded
                    }
                }

                // Folder Color & Style Picker Grid (KDE .directory standard)
                Grid {
                    visible: (shellRoot.promptModalMode === "new_folder" && shellRoot.promptFolderPickerExpanded) || shellRoot.promptModalMode === "customize_folder"
                    anchors.horizontalCenter: parent.horizontalCenter
                    columns: 6
                    spacing: 8

                    Repeater {
                        model: [
                            "blue.png", "green.png", "important.png", "blue-code.png", "green-code.png", "blue-games.png",
                            "green-games.png", "blue-music.png", "green-music.png", "blue-photos.png", "green-photos.png", "blue-downloads.png",
                            "green-downloads.png", "blue-github.png", "green-github.png", "blue-home.png", "green-home.png", "blue-arch.png"
                        ]

                        delegate: Rectangle {
                            required property string modelData
                            readonly property string fullPath: "/usr/share/icons/ArcadeCandy/folders/" + modelData
                            readonly property bool isPicked: shellRoot.promptModalIcon === fullPath
                            width: 44
                            height: 44
                            radius: 12
                            color: isPicked ? shellRoot.themeAccentSoft : (fPickM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                            border.width: isPicked ? 2 : 1
                            border.color: isPicked ? shellRoot.themeAccent : shellRoot.themeRim

                            Image {
                                anchors.centerIn: parent
                                width: 30
                                height: 30
                                source: "file://" + parent.fullPath
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            MouseArea {
                                id: fPickM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.promptModalIcon = parent.fullPath
                            }
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 38
                        radius: 19
                        color: pCancelM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }

                        MouseArea {
                            id: pCancelM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.promptModalOpen = false
                        }
                    }

                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 38
                        radius: 19
                        color: pSaveM.containsMouse ? shellRoot.themeAccent : shellRoot.themeAccentSoft

                        Text {
                            anchors.centerIn: parent
                            text: shellRoot.promptModalMode === "rename" ? "Rename" : (shellRoot.promptModalMode === "customize_folder" ? "Apply" : "Create")
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }

                        MouseArea {
                            id: pSaveM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: promptInput.submitPrompt()
                        }
                    }
                }
            }
        }
    }

    Timer {
        id: promptRefreshTimer
        interval: 220
        onTriggered: if (!desktopEntriesProc.running) desktopEntriesProc.running = true
    }
}

