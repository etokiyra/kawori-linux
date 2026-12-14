import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import SddmComponents 2.0

Rectangle {
    id: root
    width: Screen.width
    height: Screen.height
    color: "#101010"

    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Rectangle {
        anchors.fill: parent
        color: "#64000000"
    }

    Column {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 72
        anchors.bottomMargin: 64
        spacing: 2

        Text {
            text: Qt.formatTime(new Date(), "HH:mm")
            color: "#f3ece7"
            font.family: "Inter"
            font.pixelSize: 64
            font.weight: Font.Light
        }
        Text {
            text: Qt.formatDate(new Date(), "dddd, d MMMM")
            color: "#cbbfb8"
            font.family: "Inter"
            font.pixelSize: 17
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 390
        height: form.implicitHeight + 72
        radius: 24
        color: "#d9101010"
        border.color: "#2effffff"
        border.width: 1

        ColumnLayout {
            id: form
            anchors.fill: parent
            anchors.margins: 36
            spacing: 16

            Text {
                text: "Kawori Linux"
                color: "#f4ede8"
                font.family: "Inter"
                font.pixelSize: 26
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            Text {
                text: "Hanami"
                color: "#b9a79f"
                font.family: "Inter"
                font.pixelSize: 13
                font.letterSpacing: 2
                Layout.fillWidth: true
                Layout.topMargin: -10
            }

            TextField {
                id: user
                text: userModel.lastUser
                placeholderText: "Username"
                font.family: "Inter"
                font.pixelSize: 15
                color: "#f4ede8"
                placeholderTextColor: "#8f827b"
                selectByMouse: true
                Layout.fillWidth: true
                Layout.topMargin: 8
                background: Rectangle {
                    radius: 10
                    color: "#22ffffff"
                    border.color: user.activeFocus ? "#d8a7a0" : "#26ffffff"
                }
            }

            TextField {
                id: password
                echoMode: TextInput.Password
                placeholderText: "Password"
                font.family: "Inter"
                font.pixelSize: 15
                color: "#f4ede8"
                placeholderTextColor: "#8f827b"
                selectByMouse: true
                Layout.fillWidth: true
                onAccepted: sddm.login(user.text, password.text, session.currentIndex)
                background: Rectangle {
                    radius: 10
                    color: "#22ffffff"
                    border.color: password.activeFocus ? "#d8a7a0" : "#26ffffff"
                }
            }

            ComboBox {
                id: session
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex
                font.family: "Inter"
                Layout.fillWidth: true
                background: Rectangle {
                    radius: 10
                    color: "#22ffffff"
                    border.color: "#26ffffff"
                }
            }

            Button {
                text: "Log in"
                font.family: "Inter"
                font.pixelSize: 15
                Layout.fillWidth: true
                Layout.topMargin: 4
                contentItem: Text {
                    text: parent.text
                    color: "#171313"
                    font: parent.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 10
                    color: parent.down ? "#c4958e" : "#d8a7a0"
                }
                onClicked: sddm.login(user.text, password.text, session.currentIndex)
            }

            Text {
                id: message
                text: ""
                color: "#e9a6a0"
                font.family: "Inter"
                font.pixelSize: 12
                visible: text !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }
    }

    Row {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 40
        spacing: 10

        Repeater {
            model: [
                { label: "Shut down", action: "powerOff", enabled: sddm.canPowerOff },
                { label: "Restart", action: "reboot", enabled: sddm.canReboot },
                { label: "Sleep", action: "suspend", enabled: sddm.canSuspend }
            ]
            delegate: Button {
                text: modelData.label
                enabled: modelData.enabled
                flat: true
                font.family: "Inter"
                font.pixelSize: 12
                contentItem: Text {
                    text: parent.text
                    color: parent.enabled ? "#e8dfd9" : "#8a7f79"
                    font: parent.font
                }
                onClicked: {
                    if (modelData.action === "powerOff")
                        sddm.powerOff()
                    else if (modelData.action === "reboot")
                        sddm.reboot()
                    else
                        sddm.suspend()
                }
            }
        }
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            message.text = "Login failed. Check the user name and password."
            password.text = ""
            password.forceActiveFocus()
        }
    }

    Component.onCompleted: password.forceActiveFocus()
}
