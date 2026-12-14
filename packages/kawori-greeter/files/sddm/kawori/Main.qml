import QtQuick 2.15
import QtQuick.Window 2.15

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

    Text {
        x: 72
        y: parent.height - 172
        text: Qt.formatTime(new Date(), "HH:mm")
        color: "#f3ece7"
        font.family: "Inter"
        font.pixelSize: 64
    }

    Text {
        x: 74
        y: parent.height - 96
        text: Qt.formatDate(new Date(), "dddd, d MMMM")
        color: "#cbbfb8"
        font.family: "Inter"
        font.pixelSize: 17
    }

    Rectangle {
        id: card
        width: 390
        height: 360
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        radius: 24
        color: "#e0101010"
        border.color: "#2effffff"
        border.width: 1

        Text {
            x: 36
            y: 30
            text: "Kawori Linux"
            color: "#f4ede8"
            font.family: "Inter"
            font.pixelSize: 26
        }

        Text {
            x: 36
            y: 66
            text: "Hanami"
            color: "#b9a79f"
            font.family: "Inter"
            font.pixelSize: 12
            font.letterSpacing: 2
        }

        Rectangle {
            x: 36
            y: 100
            width: parent.width - 72
            height: 42
            radius: 10
            color: "#22ffffff"
            border.color: user.activeFocus ? "#d8a7a0" : "#26ffffff"

            TextInput {
                id: user
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                text: userModel.lastUser
                color: "#f4ede8"
                font.family: "Inter"
                font.pixelSize: 15
                selectByMouse: true
            }
        }

        Rectangle {
            x: 36
            y: 152
            width: parent.width - 72
            height: 42
            radius: 10
            color: "#22ffffff"
            border.color: password.activeFocus ? "#d8a7a0" : "#26ffffff"

            TextInput {
                id: password
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: "#f4ede8"
                font.family: "Inter"
                font.pixelSize: 15
                selectByMouse: true
                onAccepted: sddm.login(user.text, password.text, sessionModel.lastIndex)
            }
        }

        Rectangle {
            id: loginButton
            x: 36
            y: 232
            width: parent.width - 72
            height: 42
            radius: 10
            color: loginArea.pressed ? "#c4958e" : "#d8a7a0"

            Text {
                anchors.centerIn: parent
                text: "Log in"
                color: "#171313"
                font.family: "Inter"
                font.pixelSize: 15
            }

            MouseArea {
                id: loginArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.login(user.text, password.text, sessionModel.lastIndex)
            }
        }

        Text {
            id: message
            x: 36
            y: 286
            width: parent.width - 72
            text: ""
            color: "#e9a6a0"
            font.family: "Inter"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            visible: text !== ""
        }
    }

    Text {
        id: powerOff
        x: parent.width - 250
        y: 40
        text: "Shut down"
        color: "#e8dfd9"
        font.family: "Inter"
        font.pixelSize: 12
        visible: sddm.canPowerOff
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sddm.powerOff()
        }
    }

    Text {
        id: reboot
        x: parent.width - 160
        y: 40
        text: "Restart"
        color: "#e8dfd9"
        font.family: "Inter"
        font.pixelSize: 12
        visible: sddm.canReboot
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sddm.reboot()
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
