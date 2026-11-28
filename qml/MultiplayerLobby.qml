import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/**
 * @brief MultiplayerLobby.qml provides team/mode selection right after intro,
 * plus the 2-4 player LAN multiplayer host and join lobby system.
 */
Rectangle {
    id: root
    anchors.fill: parent
    color: "#e60a0c10" // Dark tactical semi-transparent backdrop

    property var networkManager: null
    property var gameManager: null
    property var levelManager: null

    signal singlePlayerRequested()
    signal multiplayerGameStarted(int levelIndex)
    signal closeRequested()

    // Internal state: "team_select" | "lobby_menu" | "in_lobby"
    property string currentView: "team_select"

    // Synchronize view with networkManager state
    Connections {
        target: networkManager
        function onInLobbyChanged() {
            if (networkManager && networkManager.inLobby) {
                root.currentView = "in_lobby"
            }
        }
        function onGameStartRequested(levelIndex) {
            root.multiplayerGameStarted(levelIndex)
        }
    }

    // ==================== 1. TEAM / MODE SELECTION VIEW ====================
    Rectangle {
        id: teamSelectCard
        visible: root.currentView === "team_select"
        anchors.centerIn: parent
        width: 680
        height: 520
        color: "#f010141b"
        border.color: "#00f0ff"
        border.width: 2
        radius: 0

        Column {
            anchors.fill: parent
            anchors.margins: 28
            spacing: 20

            // Header Banner
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "PROJECT VANGUARD // 2039"
                    color: "#00f0ff"
                    font.pixelSize: 13
                    font.bold: true
                    font.letterSpacing: 3
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "OPERATION DEPLOYMENT PROTOCOL"
                    color: "#ffffff"
                    font.pixelSize: 24
                    font.bold: true
                    font.letterSpacing: 2
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "CHOOSE YOUR MISSION PARTICIPATION MODE"
                    color: "#8395a7"
                    font.pixelSize: 12
                    font.bold: true
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 320
                    height: 2
                    color: "#00f0ff"
                }
            }

            // Deployment Choice Cards (Solo vs Co-op Squad)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 24

                // Option 1: Solo Survivor (Single Player)
                Rectangle {
                    width: 290
                    height: 290
                    color: soloHover.hovered ? "#182635" : "#131b24"
                    border.color: soloHover.hovered ? "#00f0ff" : "#2d4052"
                    border.width: 2

                    HoverHandler { id: soloHover }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 14

                        Text {
                            text: "👤"
                            font.pixelSize: 36
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: "SOLO SURVIVOR"
                            color: "#ffffff"
                            font.pixelSize: 16
                            font.bold: true
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: "SINGLE-PLAYER CAMPAIGN"
                            color: "#00f0ff"
                            font.pixelSize: 11
                            font.bold: true
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: "Deploy alone into the facility. Standard single-player campaign as usual with full riddle, stealth, and combat puzzles."
                            color: "#a4b0be"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Item { Layout.fillHeight: true; height: 1 }

                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            height: 42
                            focusPolicy: Qt.NoFocus
                            contentItem: Text {
                                text: "▶  DEPLOY SOLO"
                                color: "#ffffff"
                                font.pixelSize: 12
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                color: soloBtnHover.hovered ? "#00a8c6" : "#007a8f"
                                border.color: "#00f0ff"
                                border.width: 1
                            }
                            HoverHandler { id: soloBtnHover }
                            onClicked: {
                                root.singlePlayerRequested()
                            }
                        }
                    }
                }

                // Option 2: Facility Survivors (Multiplayer 2-4 Players)
                Rectangle {
                    width: 290
                    height: 290
                    color: multiHover.hovered ? "#262118" : "#1f1b13"
                    border.color: multiHover.hovered ? "#ff9900" : "#544026"
                    border.width: 2

                    HoverHandler { id: multiHover }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 14

                        Text {
                            text: "👥"
                            font.pixelSize: 36
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: "FACILITY SQUAD"
                            color: "#ffffff"
                            font.pixelSize: 16
                            font.bold: true
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: "CO-OP MULTIPLAYER (2-4 PLAYERS)"
                            color: "#ff9900"
                            font.pixelSize: 11
                            font.bold: true
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: "Form or join a local network team of 2–4 facility survivors. See each other in full 3D, fight enemies and solve access keys together."
                            color: "#a4b0be"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Item { Layout.fillHeight: true; height: 1 }

                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            height: 42
                            focusPolicy: Qt.NoFocus
                            contentItem: Text {
                                text: "👥  JOIN / HOST TEAM"
                                color: "#ffffff"
                                font.pixelSize: 12
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                color: multiBtnHover.hovered ? "#e67e22" : "#b35b12"
                                border.color: "#ff9900"
                                border.width: 1
                            }
                            HoverHandler { id: multiBtnHover }
                            onClicked: {
                                if (networkManager) {
                                    networkManager.refreshLobbies()
                                }
                                root.currentView = "lobby_menu"
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== 2. LOBBY MENU (HOST OR JOIN) ====================
    Rectangle {
        id: lobbyMenuCard
        visible: root.currentView === "lobby_menu"
        anchors.centerIn: parent
        width: 720
        height: 560
        color: "#f010141b"
        border.color: "#ff9900"
        border.width: 2
        radius: 0

        Column {
            anchors.fill: parent
            anchors.margins: 28
            spacing: 16

            // Title & Back Button
            Row {
                width: parent.width
                spacing: 12

                Button {
                    width: 90
                    height: 36
                    focusPolicy: Qt.NoFocus
                    contentItem: Text {
                        text: "◀ BACK"
                        color: "#ffffff"
                        font.pixelSize: 11
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        color: backHover.hovered ? "#3d4852" : "#222a33"
                        border.color: "#576574"
                        border.width: 1
                    }
                    HoverHandler { id: backHover }
                    onClicked: root.currentView = "team_select"
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        text: "MULTIPLAYER LOBBY // LAN CO-OP"
                        color: "#ff9900"
                        font.pixelSize: 18
                        font.bold: true
                        font.letterSpacing: 1
                    }
                    Text {
                        text: "2 to 4 Players on the same local network"
                        color: "#8395a7"
                        font.pixelSize: 11
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: "#3d4852" }

            Row {
                width: parent.width
                spacing: 24

                // Left Panel: Host a New Lobby
                Rectangle {
                    width: 310
                    height: 340
                    color: "#181d24"
                    border.color: "#e67e22"
                    border.width: 1

                    Column {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 14

                        Text {
                            text: "HOST A FIRETEAM"
                            color: "#ff9900"
                            font.pixelSize: 15
                            font.bold: true
                        }

                        Text {
                            text: "Start a new room as Host (Player 1 - Tactical Blue). A 4-digit code and local IP will be generated for your squad to join."
                            color: "#a4b0be"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            width: parent.width
                        }

                        Rectangle {
                            width: parent.width
                            height: 48
                            color: "#101418"
                            border.color: "#3d4852"
                            border.width: 1

                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                Text { text: "🌐"; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: "LOCAL LAN DISCOVERY ACTIVE"
                                    color: "#2ecc71"
                                    font.pixelSize: 10
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        Item { height: 10; width: 1 }

                        Button {
                            width: parent.width
                            height: 48
                            focusPolicy: Qt.NoFocus
                            contentItem: Text {
                                text: "⚡  CREATE LOBBY (HOST)"
                                color: "#ffffff"
                                font.pixelSize: 13
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                color: hostBtnHover.hovered ? "#e67e22" : "#c06310"
                                border.color: "#ff9900"
                                border.width: 2
                            }
                            HoverHandler { id: hostBtnHover }
                            onClicked: {
                                if (networkManager) {
                                    networkManager.hostLobby()
                                    root.currentView = "in_lobby"
                                }
                            }
                        }
                    }
                }

                // Right Panel: Join via Code or LAN List
                Rectangle {
                    width: 330
                    height: 340
                    color: "#181d24"
                    border.color: "#00f0ff"
                    border.width: 1

                    Column {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 12

                        Text {
                            text: "JOIN VIA CODE OR IP"
                            color: "#00f0ff"
                            font.pixelSize: 15
                            font.bold: true
                        }

                        // Code Input Row
                        Row {
                            width: parent.width
                            spacing: 8

                            TextField {
                                id: codeInput
                                width: parent.width - 98
                                height: 42
                                placeholderText: "4-Digit Code / IP"
                                color: "#ffffff"
                                font.pixelSize: 13
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                background: Rectangle {
                                    color: "#10141a"
                                    border.color: codeInput.activeFocus ? "#00f0ff" : "#3d4852"
                                    border.width: 1
                                }
                            }

                            Button {
                                width: 90
                                height: 42
                                focusPolicy: Qt.NoFocus
                                contentItem: Text {
                                    text: "JOIN"
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.bold: true
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                                background: Rectangle {
                                    color: joinBtnHover.hovered ? "#00a8c6" : "#007a8f"
                                    border.color: "#00f0ff"
                                    border.width: 1
                                }
                                HoverHandler { id: joinBtnHover }
                                onClicked: {
                                    if (networkManager && codeInput.text.trim().length > 0) {
                                        networkManager.joinLobby(codeInput.text.trim())
                                    }
                                }
                            }
                        }

                        Text {
                            text: "DISCOVERED LAN LOBBIES:"
                            color: "#8395a7"
                            font.pixelSize: 11
                            font.bold: true
                        }

                        // Discovered Lobbies ListView
                        ListView {
                            width: parent.width
                            height: 140
                            clip: true
                            model: networkManager ? networkManager.discoveredLobbies : []
                            spacing: 6

                            delegate: Rectangle {
                                width: parent.width
                                height: 40
                                color: lobbyItemHover.hovered ? "#232e3a" : "#131b24"
                                border.color: "#00f0ff"
                                border.width: 1

                                HoverHandler { id: lobbyItemHover }

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    Text {
                                        text: "SQUAD #" + modelData.code
                                        color: "#ffffff"
                                        font.bold: true
                                        font.pixelSize: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "(" + modelData.playerCount + "/" + modelData.maxPlayers + ")"
                                        color: "#2ecc71"
                                        font.bold: true
                                        font.pixelSize: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Item { Layout.fillWidth: true; width: 10 }

                                    Button {
                                        width: 65
                                        height: 26
                                        anchors.verticalCenter: parent.verticalCenter
                                        contentItem: Text {
                                            text: "CONNECT"
                                            color: "#ffffff"
                                            font.pixelSize: 10
                                            font.bold: true
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        background: Rectangle {
                                            color: "#00a8c6"
                                        }
                                        onClicked: {
                                            if (networkManager) {
                                                networkManager.joinLobby(modelData.code)
                                            }
                                        }
                                    }
                                }
                            }

                            // Empty placeholder if none discovered
                            Text {
                                visible: parent.count === 0
                                anchors.centerIn: parent
                                text: "Searching LAN for active fireteams..."
                                color: "#576574"
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }

            // Bottom status message
            Text {
                text: networkManager ? networkManager.statusMessage : ""
                color: "#f1c40f"
                font.pixelSize: 11
                font.bold: true
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    // ==================== 3. IN LOBBY ROOM VIEW ====================
    Rectangle {
        id: inLobbyCard
        visible: root.currentView === "in_lobby"
        anchors.centerIn: parent
        width: 720
        height: 580
        color: "#f010141b"
        border.color: "#2ecc71"
        border.width: 2
        radius: 0

        Column {
            anchors.fill: parent
            anchors.margins: 28
            spacing: 16

            // Header Row: Lobby Code & IP Display
            Row {
                width: parent.width
                spacing: 16

                Column {
                    spacing: 4
                    Text {
                        text: "FIRETEAM LOBBY"
                        color: "#2ecc71"
                        font.pixelSize: 14
                        font.bold: true
                        font.letterSpacing: 2
                    }
                    Row {
                        spacing: 8
                        Text {
                            text: "LOBBY CODE:"
                            color: "#8395a7"
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle {
                            color: "#1c281e"
                            border.color: "#2ecc71"
                            border.width: 1
                            width: 100
                            height: 32
                            Text {
                                anchors.centerIn: parent
                                text: networkManager ? networkManager.lobbyCode : "----"
                                color: "#2ecc71"
                                font.pixelSize: 18
                                font.bold: true
                                font.letterSpacing: 2
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true; width: 40 }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Text {
                        text: "HOST IP (DIRECT JOIN):"
                        color: "#8395a7"
                        font.pixelSize: 10
                        font.bold: true
                    }
                    Text {
                        text: networkManager ? networkManager.hostAddress : "127.0.0.1"
                        color: "#00f0ff"
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                Button {
                    width: 110
                    height: 36
                    anchors.verticalCenter: parent.verticalCenter
                    focusPolicy: Qt.NoFocus
                    contentItem: Text {
                        text: "LEAVE LOBBY"
                        color: "#e74c3c"
                        font.pixelSize: 11
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        color: leaveHover.hovered ? "#4a1c17" : "#241311"
                        border.color: "#e74c3c"
                        border.width: 1
                    }
                    HoverHandler { id: leaveHover }
                    onClicked: {
                        if (networkManager) {
                            networkManager.leaveLobby()
                        }
                        root.currentView = "lobby_menu"
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: "#3d4852" }

            // Connected Players Grid (Slots 1 to 4)
            Text {
                text: "CONNECTED SURVIVORS (" + (networkManager ? networkManager.playerCount : 1) + " / 4):"
                color: "#ffffff"
                font.pixelSize: 12
                font.bold: true
            }

            Grid {
                width: parent.width
                columns: 2
                spacing: 12

                Repeater {
                    model: 4

                    Rectangle {
                        width: 325
                        height: 72
                        readonly property var peer: (networkManager && modelData < networkManager.players.length)
                            ? networkManager.players[modelData] : null

                        color: peer ? "#18221b" : "#13161a"
                        border.color: peer ? peer.color : "#2f3640"
                        border.width: peer ? 2 : 1

                        Row {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            // Player Identification Color Badge Box
                            Rectangle {
                                width: 44
                                height: 44
                                color: peer ? peer.color : "#22272e"
                                border.color: "#ffffff"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "P" + (modelData + 1)
                                    color: "#ffffff"
                                    font.pixelSize: 16
                                    font.bold: true
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Text {
                                    text: peer ? peer.name : "Slot " + (modelData + 1) + " (Open)"
                                    color: peer ? "#ffffff" : "#718093"
                                    font.pixelSize: 13
                                    font.bold: true
                                }

                                Text {
                                    text: peer ? (peer.isHost ? "ROLE: SQUAD HOST" : "ROLE: FIRETEAM MEMBER") : "Waiting for player to connect via code..."
                                    color: peer ? peer.color : "#57606f"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }

                            Item { Layout.fillWidth: true; width: 10 }

                            // Status Tag
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 65
                                height: 24
                                color: peer ? "#1c3823" : "#1a1e24"
                                border.color: peer ? "#2ecc71" : "#3d4852"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: peer ? "READY" : "EMPTY"
                                    color: peer ? "#2ecc71" : "#718093"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: "#3d4852" }

            // Mission Launch Area
            Row {
                width: parent.width
                spacing: 16

                Column {
                    spacing: 4
                    Text {
                        text: "TARGET OPERATION:"
                        color: "#8395a7"
                        font.pixelSize: 10
                        font.bold: true
                    }
                    Text {
                        text: "LEVEL 1 // FABRICATION PLANT"
                        color: "#f1c40f"
                        font.pixelSize: 14
                        font.bold: true
                    }
                }

                Item { Layout.fillWidth: true; width: 40 }

                // Launch Mission Button (Host only)
                Button {
                    visible: networkManager && networkManager.isHost
                    width: 260
                    height: 48
                    focusPolicy: Qt.NoFocus
                    contentItem: Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Text { text: "🚀"; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: "LAUNCH MISSION"
                            color: "#ffffff"
                            font.pixelSize: 14
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    background: Rectangle {
                        color: launchHover.hovered ? "#27ae60" : "#1e824c"
                        border.color: "#2ecc71"
                        border.width: 2
                    }
                    HoverHandler { id: launchHover }
                    onClicked: {
                        if (networkManager) {
                            var lvl = 1
                            if (levelManager) {
                                lvl = levelManager.currentLevel > 0 ? levelManager.currentLevel : 1
                            }
                            networkManager.startMultiplayerGame(lvl)
                        }
                    }
                }

                // Waiting Indicator (Client only)
                Rectangle {
                    visible: networkManager && !networkManager.isHost
                    width: 260
                    height: 48
                    color: "#16202c"
                    border.color: "#00f0ff"
                    border.width: 1

                    Row {
                        anchors.centerIn: parent
                        spacing: 10
                        BusyIndicator {
                            width: 24
                            height: 24
                            running: true
                        }
                        Text {
                            text: "WAITING FOR HOST TO LAUNCH..."
                            color: "#00f0ff"
                            font.pixelSize: 11
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // Bottom Status Message
            Text {
                text: networkManager ? networkManager.statusMessage : ""
                color: "#2ecc71"
                font.pixelSize: 11
                font.bold: true
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }
}
