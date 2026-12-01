import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/**
 * @brief HUD.qml provides the heads-up display overlay for the FPS game.
 * 
 * Adheres to the Minecraft/pixel-art aesthetic:
 * - Crisp hard-edged rectangular bars (orange for player, red for enemy)
 * - 5 blocky bullet indicators for the sniper magazine
 * - Retro score badge and ammo counters
 * - Precision center crosshair (hides when scoped)
 * - Reloading indicator and objective prompts
 */
Item {
    id: root
    anchors.fill: parent

    // Properties bound to C++ game entities
    property int playerHealth: 100
    property int playerMaxHealth: 100
    property int ammo: 5
    property int maxAmmo: 5
    property int reserveAmmo: 20
    property bool isReloading: false
    property real reloadProgress: 0.0
    property bool isScoped: false
    property int score: 0
    property int enemyHealth: 100
    property int enemyMaxHealth: 100
    property bool enemyDead: false
    property string enemyState: "IDLE"
    property string enemyType: "NONE"
    property int activeEnemyCount: 0
    property string objectiveText: ""
    property string hitFeedbackText: ""
    property color hitFeedbackColor: "#ffffff"

    // Weapon & Arsenal Info (Stage V6 & Shotgun)
    property int weaponIndex: 0
    property bool hasHeavyWeapon: false
    property bool hasShotgun: false
    property string weaponName: "SNIPER RIFLE"
    property int sniperAmmo: 5
    property int sniperReserve: 20
    property int heavyAmmo: 30
    property int heavyReserve: 90
    property int shotgunAmmo: 1
    property int shotgunReserve: 6

    // Inventory Item Counters (Stage 11)
    property int foodPacks: 1
    property int bandages: 1
    property int medkits: 0

    // Level 3 Boss Arena Info (Stage V7)
    property bool isLevel3: false
    property int activeVents: 4
    property int totalVents: 4
    property int totalVentHp: 600
    property int maxTotalVentHp: 600
    property var bossArenaRef: null

    // Level Identification & Performance (Stage V8)
    property string levelName: "FABRICATION FLOORS"
    property string difficultyName: "EASY"
    property int fps: 60
    property real damageFlashIntensity: 0.0
    property real healFlashIntensity: 0.0

    // Hallway Darkness & Tactical Flashlight Status
    property bool flashlightActive: true
    property bool hallwayDarknessActive: true

    // Contextual Door Interaction Prompt (continuously updated when targeting a door)
    property string interactionPrompt: ""

    // Four-Key Mission & Extraction Progress (Day 2)
    property int collectedKeysCount: 0
    property int totalKeysRequired: 4
    property int collectedKeysMask: 0
    property bool bossCompleted: false
    property bool extractionAvailable: false

    // 20-Minute Campaign Mission Timer properties
    property string formattedTime: "20:00"
    property bool isTimerWarning: false
    property bool isTimerCritical: false
    property real timeRemaining: 1200.0
    property bool timerBlink: false

    Timer {
        id: timerBlinkTimer
        interval: 400
        repeat: true
        running: root.isTimerCritical
        onTriggered: root.timerBlink = !root.timerBlink
    }

    // Gas Leak Environmental Hazard properties
    property bool gasLeakActive: false
    property bool playerInGasZone: false
    property string gasLeakSectorName: ""
    property int gasLeakRemainingSeconds: 0
    property int gasLeakRepairStage: 0

    // Investigation Notebook
    property bool notebookExpanded: false

    function toggleNotebook() {
        notebookExpanded = !notebookExpanded
    }

    // Movement & Stance Indicators
    property bool isCrawling: false
    property bool isCrouching: false
    property bool isSprinting: false

    // Minimap references (Phase 4)
    property var levelManagerRef: null
    property var playerRef: null
    property var puzzleManagerRef: null
    property var enemyManagerRef: null

    function toggleMinimap() {
        if (minimap) {
            minimap.toggleExpanded()
        }
    }

    // ==================== FULLSCREEN DAMAGE & HEAL FLASHES ====================
    Rectangle {
        id: damageOverlay
        anchors.fill: parent
        color: "#e74c3c"
        opacity: Math.min(0.6, root.damageFlashIntensity * 0.6)
        visible: opacity > 0.01
        z: 99
    }

    Rectangle {
        id: healOverlay
        anchors.fill: parent
        color: "#2ecc71"
        opacity: Math.min(0.35, root.healFlashIntensity * 0.35)
        visible: opacity > 0.01
        z: 99
    }

    Rectangle {
        id: toxicGasOverlay
        anchors.fill: parent
        color: "#2ecc71"
        opacity: (root.gasLeakActive && root.playerInGasZone) ? 0.32 : 0.0
        visible: opacity > 0.01
        z: 98
        Behavior on opacity { NumberAnimation { duration: 300 } }
    }

    // ==================== TOP-CENTER: STATUS & MISSION TIMER BAR ====================
    Row {
        id: topCenterBar
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 20
        spacing: 12
        z: 10

        // Level Name & Difficulty Badge
        Rectangle {
            id: levelNameCard
            width: levelRow.width + 32
            height: 34
            color: "#d9101216"
            border.color: root.isLevel3 ? "#e74c3c" : "#3498db"
            border.width: 2
            radius: 0

            Row {
                id: levelRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    color: root.isLevel3 ? "#e74c3c" : "#3498db"
                }

                Text {
                    text: root.levelName.toUpperCase()
                    color: "#ffffff"
                    font.pixelSize: 12
                    font.bold: true
                    font.letterSpacing: 2
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: "#4a4f59"
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: diffText.width + 10
                    height: 18
                    color: root.difficultyName.toUpperCase() === "HARD" ? "#40e74c3c" : "#402ecc71"
                    border.color: root.difficultyName.toUpperCase() === "HARD" ? "#e74c3c" : "#2ecc71"
                    border.width: 1

                    Text {
                        id: diffText
                        anchors.centerIn: parent
                        text: root.difficultyName.toUpperCase()
                        color: root.difficultyName.toUpperCase() === "HARD" ? "#ff7675" : "#2ecc71"
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 1
                    }
                }
            }
        }

        // 20-Minute Campaign Mission Timer Badge
        Rectangle {
            id: missionTimerCard
            width: timerRow.width + 24
            height: 34
            color: root.isTimerCritical
                   ? (root.timerBlink ? "#59ff3333" : "#33ff3333")
                   : (root.isTimerWarning ? "#33f39c12" : "#d9101216")
            border.color: root.isTimerCritical
                          ? "#ff3333"
                          : (root.isTimerWarning ? "#f39c12" : "#00f0ff")
            border.width: root.isTimerCritical ? 2 : 1.5
            radius: 0

            Row {
                id: timerRow
                anchors.centerIn: parent
                spacing: 8

                // Pulsing Status LED / Stopwatch Indicator
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: root.isTimerCritical
                           ? (root.timerBlink ? "#ff3333" : "#660000")
                           : (root.isTimerWarning ? "#f39c12" : "#00f0ff")
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "MISSION CLOCK"
                    color: "#8395a7"
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.formattedTime
                    color: root.isTimerCritical
                           ? "#ff4d4d"
                           : (root.isTimerWarning ? "#f1c40f" : "#00f0ff")
                    font.pixelSize: 14
                    font.bold: true
                    font.family: "Consolas, Courier, monospace"
                    font.letterSpacing: 1
                }
            }
        }
    }

    // ==================== BIOHAZARD GAS LEAK WARNING BANNER ====================
    Rectangle {
        id: gasLeakBanner
        anchors.top: topCenterBar.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(420, bannerRow.width + 40)
        height: 38
        color: (root.gasLeakRemainingSeconds <= 10) ? "#e6330000" : "#d91b0000"
        border.color: (root.gasLeakRemainingSeconds <= 10) ? "#ff3333" : "#f39c12"
        border.width: 2
        radius: 3
        visible: false
        z: 100

        RowLayout {
            id: bannerRow
            anchors.centerIn: parent
            spacing: 10

            Text {
                text: "☣"
                color: (root.gasLeakRemainingSeconds <= 10) ? "#ff3333" : "#f1c40f"
                font.pixelSize: 18
                font.bold: true
            }

            Text {
                text: "CRITICAL GAS LEAK: " + root.gasLeakRemainingSeconds + "s // REPAIR AT: " + root.gasLeakSectorName.toUpperCase() + " (" + root.gasLeakRepairStage + "/3 STAGES)"
                color: (root.gasLeakRemainingSeconds <= 10) ? "#ff4d4d" : "#f39c12"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1
            }

            Text {
                text: "☣"
                color: (root.gasLeakRemainingSeconds <= 10) ? "#ff3333" : "#f1c40f"
                font.pixelSize: 18
                font.bold: true
            }
        }
    }

    // ==================== TOP-CENTER: LEVEL 3 BOSS HEALTH PANEL ====================
    Rectangle {
        id: bossHealthPanel
        anchors.top: gasLeakBanner.visible ? gasLeakBanner.bottom : topCenterBar.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 6
        width: 460
        height: 64
        color: "#f00c0f14"
        border.color: (root.totalVentHp <= 0) ? "#2ecc71" : "#00e5ff"
        border.width: 2
        visible: root.isLevel3
        z: 10

        Column {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 3

            // Row 1: Title & Overall HP Counter
            Row {
                width: parent.width

                Row {
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7
                        height: 7
                        color: (root.totalVentHp <= 0) ? "#2ecc71" : "#00e5ff"
                    }
                    Text {
                        text: "VANGUARD MAINFRAME // COOLANT INTEGRITY"
                        color: "#ffffff"
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1
                    }
                }

                Item {
                    width: parent.width - 290
                    height: 1
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.totalVentHp + " / " + root.maxTotalVentHp + " HP"
                    color: root.totalVentHp > 250 ? "#00e5ff" : (root.totalVentHp > 100 ? "#f39c12" : "#e74c3c")
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            // Row 2: Master Coolant Health Bar
            Rectangle {
                width: parent.width
                height: 12
                color: "#161920"
                border.color: "#343840"
                border.width: 1

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 1
                    width: Math.max(0, (parent.width - 2) * (root.totalVentHp / Math.max(1, root.maxTotalVentHp)))
                    color: root.totalVentHp > 300 ? "#00e5ff" : (root.totalVentHp > 150 ? "#f39c12" : "#e74c3c")

                    Behavior on width {
                        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                    }
                }
            }

            // Row 3: 4 Individual Vent Micro-Indicators
            Row {
                width: parent.width
                spacing: 5

                Repeater {
                    model: 4
                    Rectangle {
                        width: (parent.width - 15) / 4
                        height: 18
                        readonly property bool isDestroyed: root.bossArenaRef ? root.bossArenaRef.isVentDestroyed(index) : false
                        readonly property int ventHp: root.bossArenaRef ? root.bossArenaRef.ventHealth(index) : 150
                        color: isDestroyed ? "#16181d" : "#1c222b"
                        border.color: isDestroyed ? "#2ecc71" : "#00e5ff"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: parent.isDestroyed ? ("VENT " + (index + 1) + ": DOWN") : ("VENT " + (index + 1) + ": " + parent.ventHp)
                            color: parent.isDestroyed ? "#2ecc71" : "#ffffff"
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                }
            }
        }
    }

    // ==================== TOP-LEFT: PLAYER HEALTH BAR ====================
    Rectangle {
        id: healthCard
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 24
        anchors.leftMargin: 24
        width: 240
        height: 54
        color: "#d9101216"
        border.color: "#343840"
        border.width: 2
        radius: 0 // Hard pixel edges

        Column {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 4

            Row {
                width: parent.width
                spacing: 6

                Text {
                    text: "PLAYER"
                    color: "#ffffff"
                    font.pixelSize: 11
                    font.bold: true
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 14
                    width: stanceText.width + 8
                    color: root.isCrawling ? "#309b59b6" : (root.isCrouching ? "#303498db" : (root.isSprinting ? "#30e67e22" : "#20ffffff"))
                    border.color: root.isCrawling ? "#9b59b6" : (root.isCrouching ? "#3498db" : (root.isSprinting ? "#e67e22" : "#7f8c8d"))
                    border.width: 1

                    Text {
                        id: stanceText
                        anchors.centerIn: parent
                        text: root.isCrawling ? "CRAWL" : (root.isCrouching ? "CROUCH" : (root.isSprinting ? "SPRINT" : "STAND"))
                        color: root.isCrawling ? "#c39bd3" : (root.isCrouching ? "#5dade2" : (root.isSprinting ? "#f39c12" : "#bdc3c7"))
                        font.pixelSize: 8
                        font.bold: true
                        font.letterSpacing: 1
                    }
                }

                Item { width: Math.max(8, healthCard.width - 130 - stanceText.width - 14) }

                Text {
                    text: root.playerHealth + " / " + root.playerMaxHealth + " HP"
                    color: "#e67e22"
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            // Outer Health Bar Frame
            Rectangle {
                width: parent.width
                height: 18
                color: "#20242b"
                border.color: "#4a4f59"
                border.width: 1
                radius: 0

                // Inner Orange Health Bar Fill (Dynamic Width)
                Rectangle {
                    id: healthFill
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 2
                    width: Math.max(0, (parent.width - 4) * (root.playerHealth / root.playerMaxHealth))
                    color: root.playerHealth > 25 ? "#e67e22" : "#e74c3c" // Orange, turns red on critical low HP

                    Behavior on width {
                        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                    }
                }
            }
        }
    }

    // ==================== TOP-LEFT: ACCESS KEYS MISSION PROGRESS (DAY 2) ====================
    Rectangle {
        id: accessKeysCard
        anchors.top: healthCard.bottom
        anchors.left: healthCard.left
        anchors.topMargin: 8
        width: 240
        height: 46
        color: "#d9101216"
        border.color: (root.collectedKeysCount >= root.totalKeysRequired) ? "#2ecc71" : "#343840"
        border.width: 2
        radius: 0

        Column {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 4

            Row {
                width: parent.width

                Text {
                    text: "ACCESS KEYS"
                    color: "#95a5a6"
                    font.pixelSize: 10
                    font.bold: true
                }

                Item { width: accessKeysCard.width - 132; height: 1 }

                Text {
                    text: root.collectedKeysCount + "/" + root.totalKeysRequired
                    color: (root.collectedKeysCount >= root.totalKeysRequired) ? "#2ecc71" : "#00e5ff"
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            Row {
                spacing: 6

                Repeater {
                    model: 4

                    Rectangle {
                        readonly property bool keyHeld: (root.collectedKeysMask & (1 << index)) !== 0
                        readonly property color keyAccent: {
                            switch (index) {
                            case 0: return "#00e5ff"
                            case 1: return "#2ecc71"
                            case 2: return "#f1c40f"
                            default: return "#e056fd"
                            }
                        }

                        width: 52
                        height: 16
                        color: keyHeld ? "#1b2832" : "#181b21"
                        border.color: keyHeld ? keyAccent : "#343840"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: keyHeld ? ("KEY " + (index + 1)) : ("K" + (index + 1))
                            color: keyHeld ? parent.keyAccent : "#636e72"
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                }
            }
        }
    }

    // ==================== LEVEL 3: EXTRACTION CHECKLIST ====================
    Rectangle {
        id: extractionChecklistCard
        anchors.top: accessKeysCard.bottom
        anchors.left: healthCard.left
        anchors.topMargin: 8
        width: 240
        height: 82
        visible: root.isLevel3
        color: "#d9101216"
        border.color: root.extractionAvailable ? "#2ecc71" : "#343840"
        border.width: 1
        radius: 0

        Column {
            anchors.fill: parent
            anchors.margins: 7
            spacing: 3

            Text {
                text: "EXTRACTION PROTOCOL"
                color: root.extractionAvailable ? "#2ecc71" : "#00e5ff"
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1
            }

            Text {
                readonly property bool done: root.collectedKeysCount >= root.totalKeysRequired
                text: "KEYS: " + root.collectedKeysCount + "/" + root.totalKeysRequired
                color: done ? "#2ecc71" : "#ecf0f1"
                font.pixelSize: 10
                font.bold: true
            }

            Text {
                readonly property int destroyedVents: root.totalVents - root.activeVents
                readonly property bool done: root.activeVents === 0
                text: "COOLING VENTS: " + destroyedVents + "/" + root.totalVents
                color: done ? "#2ecc71" : "#ecf0f1"
                font.pixelSize: 10
                font.bold: true
            }

            Text {
                text: "CORE: " + (root.bossCompleted ? "OVERLOADED" : "ACTIVE")
                      + "  |  EXIT: " + (root.extractionAvailable ? "AVAILABLE" : "LOCKED")
                color: root.extractionAvailable ? "#2ecc71" : "#f39c12"
                font.pixelSize: 9
                font.bold: true
            }
        }
    }

    // ==================== TOP-RIGHT: SCORE & ENEMY STATUS ====================
    Column {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 24
        anchors.rightMargin: 24
        spacing: 8

        // Tactical Minimap & Radar (Phase 4)
        Minimap {
            id: minimap
            anchors.right: parent.right
            levelManager: root.levelManagerRef
            player: root.playerRef
            puzzleManager: root.puzzleManagerRef
            enemyManager: root.enemyManagerRef
        }

        // Investigation Notebook / Clue Tracker (Level 1)
        Rectangle {
            id: notebookCard
            anchors.right: parent.right
            width: root.notebookExpanded ? 280 : 196
            height: root.notebookExpanded ? 190 : 32
            color: "#e610141d"
            border.color: (root.puzzleManagerRef && root.puzzleManagerRef.securitySolved) ? "#2ecc71" : "#f39c12"
            border.width: 1.5
            radius: 3
            visible: root.levelManagerRef && root.levelManagerRef.currentLevel === 1
            clip: true

            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleNotebook()
            }

            Column {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 4

                // Header / Compact Toggle
                Row {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "📋"
                        font.pixelSize: 12
                    }

                    Text {
                        text: "DOSSIER [N]: " + (
                            (root.puzzleManagerRef ? (
                                (root.puzzleManagerRef.clue1Found ? 1 : 0) +
                                (root.puzzleManagerRef.clue2Found ? 1 : 0) +
                                (root.puzzleManagerRef.clue3Found ? 1 : 0) +
                                (root.puzzleManagerRef.manifestClueFound ? 1 : 0)
                            ) : 0) + "/4 CLUES"
                        )
                        color: "#f39c12"
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1
                    }

                    Item { width: 1; height: 1 }

                    Text {
                        anchors.right: parent.right
                        text: root.notebookExpanded ? "▲" : "▼"
                        color: "#7f8c8d"
                        font.pixelSize: 9
                    }
                }

                // Expanded Clue Details
                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#2c3e50"
                    visible: root.notebookExpanded
                }

                Column {
                    width: parent.width
                    spacing: 3
                    visible: root.notebookExpanded

                    Text {
                        text: "1. SECTOR: " + (root.puzzleManagerRef && root.puzzleManagerRef.clue1Found ? "[5] (RECEPTION MEMO)" : "UNREAD // RECEPTION")
                        color: root.puzzleManagerRef && root.puzzleManagerRef.clue1Found ? "#00e5ff" : "#7f8c8d"
                        font.pixelSize: 9
                        font.bold: true
                    }
                    Text {
                        text: "2. SUB-LEVEL: " + (root.puzzleManagerRef && root.puzzleManagerRef.clue2Found ? "[8] (SUPERVISOR LOG)" : "UNREAD // SUPERVISOR")
                        color: root.puzzleManagerRef && root.puzzleManagerRef.clue2Found ? "#00e5ff" : "#7f8c8d"
                        font.pixelSize: 9
                        font.bold: true
                    }
                    Text {
                        text: "3. VAULT BAY: " + (root.puzzleManagerRef && root.puzzleManagerRef.clue3Found ? "[2] (ARCHIVE TERMINAL)" : "UNREAD // ARCHIVE")
                        color: root.puzzleManagerRef && root.puzzleManagerRef.clue3Found ? "#00e5ff" : "#7f8c8d"
                        font.pixelSize: 9
                        font.bold: true
                    }
                    Text {
                        text: "4. ROUTING GATE: " + (root.puzzleManagerRef && root.puzzleManagerRef.manifestClueFound ? "[4] (WAREHOUSE LOG)" : "UNREAD // WAREHOUSE")
                        color: root.puzzleManagerRef && root.puzzleManagerRef.manifestClueFound ? "#00e5ff" : "#7f8c8d"
                        font.pixelSize: 9
                        font.bold: true
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: "#2c3e50"
                    }

                    Text {
                        text: (root.puzzleManagerRef && root.puzzleManagerRef.securitySolved)
                            ? "VAULT OVERRIDE: [5824] — UNLOCKED"
                            : ((root.puzzleManagerRef && root.puzzleManagerRef.clue1Found && root.puzzleManagerRef.clue2Found && root.puzzleManagerRef.clue3Found && root.puzzleManagerRef.manifestClueFound)
                                ? "PASSCODE COMPILED: [5824] (READY)"
                                : "PASSCODE: INCOMPLETE (EXPLORE)")
                        color: (root.puzzleManagerRef && root.puzzleManagerRef.securitySolved) ? "#2ecc71" : ((root.puzzleManagerRef && root.puzzleManagerRef.clue1Found && root.puzzleManagerRef.clue2Found && root.puzzleManagerRef.clue3Found && root.puzzleManagerRef.manifestClueFound) ? "#f1c40f" : "#e74c3c")
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
            }
        }

        // Real-Time FPS Badge (Stage V8)
        Rectangle {
            anchors.right: parent.right
            width: 90
            height: 26
            color: "#d9101216"
            border.color: "#343840"
            border.width: 1
            radius: 0

            Row {
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    color: root.fps >= 50 ? "#2ecc71" : (root.fps >= 30 ? "#f1c40f" : "#e74c3c")
                }

                Text {
                    text: "FPS: " + root.fps
                    color: root.fps >= 50 ? "#2ecc71" : (root.fps >= 30 ? "#f1c40f" : "#e74c3c")
                    font.pixelSize: 11
                    font.bold: true
                }
            }
        }

        // Tactical Flashlight & Dark Hallway Shader Status Badges
        Row {
            anchors.right: parent.right
            spacing: 6

            // Flashlight Status [F]
            Rectangle {
                width: 95
                height: 24
                color: root.flashlightActive ? "#e60f2838" : "#d9101216"
                border.color: root.flashlightActive ? "#00e5ff" : "#343840"
                border.width: 1

                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5
                        height: 5
                        color: root.flashlightActive ? "#00e5ff" : "#636e72"
                    }
                    Text {
                        text: "[F] LIGHT: " + (root.flashlightActive ? "ON" : "OFF")
                        color: root.flashlightActive ? "#00e5ff" : "#7f8c8d"
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            // Hallway Shader Status [H]
            Rectangle {
                width: 112
                height: 24
                color: root.hallwayDarknessActive ? "#e61a2618" : "#d9101216"
                border.color: root.hallwayDarknessActive ? "#2ecc71" : "#343840"
                border.width: 1

                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5
                        height: 5
                        color: root.hallwayDarknessActive ? "#2ecc71" : "#636e72"
                    }
                    Text {
                        text: "[H] SHADER: " + (root.hallwayDarknessActive ? "ON" : "OFF")
                        color: root.hallwayDarknessActive ? "#2ecc71" : "#7f8c8d"
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }
        }

        // Score Badge
        Rectangle {
            anchors.right: parent.right
            width: 180
            height: 38
            color: "#d9101216"
            border.color: "#343840"
            border.width: 2
            radius: 0

            Row {
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: "SCORE"
                    color: "#95a5a6"
                    font.pixelSize: 12
                    font.bold: true
                }

                Text {
                    text: root.score.toString()
                    color: "#2ecc71"
                    font.pixelSize: 16
                    font.bold: true
                }
            }
        }

        // Active Enemy Counter
        Rectangle {
            anchors.right: parent.right
            width: 120
            height: 28
            color: "#d9101216"
            border.color: root.activeEnemyCount > 0 ? "#e74c3c" : "#343840"
            border.width: 1
            radius: 0

            Row {
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    color: root.activeEnemyCount > 0 ? "#e74c3c" : "#636e72"
                }

                Text {
                    text: "HOSTILES: " + root.activeEnemyCount
                    color: root.activeEnemyCount > 0 ? "#e74c3c" : "#636e72"
                    font.pixelSize: 10
                    font.bold: true
                }
            }
        }

        // Nearest Enemy Target Health Bar
        Rectangle {
            anchors.right: parent.right
            width: 220
            height: root.isLevel3 ? 62 : 52
            color: "#d9101216"
            border.color: "#343840"
            border.width: 2
            radius: 0
            visible: root.activeEnemyCount > 0 || !root.enemyDead

            Column {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 2

                Row {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: (root.enemyType === "NONE")
                              ? "NO TARGET"
                              : (root.enemyDead
                                 ? (root.enemyType + " [ELIMINATED]")
                                 : (root.isLevel3 ? (root.enemyType + " [MINION]") : (root.enemyType + " [" + root.enemyState + "]")))
                        color: (root.enemyType === "NONE") ? "#95a5a6" : (root.enemyDead ? "#2ecc71" : "#e74c3c")
                        font.pixelSize: 10
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true; width: 6 }

                    Text {
                        text: (root.enemyType === "NONE") ? "" : (root.enemyHealth + " / " + root.enemyMaxHealth + " HP")
                        color: root.enemyDead ? "#2ecc71" : "#ffffff"
                        font.pixelSize: 10
                        font.bold: true
                    }
                }

                // Red Enemy Health Fill
                Rectangle {
                    width: parent.width
                    height: 14
                    color: "#20242b"
                    border.color: "#4a4f59"
                    border.width: 1
                    radius: 0

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 1
                        width: Math.max(0, (parent.width - 2) * (root.enemyHealth / Math.max(1, root.enemyMaxHealth)))
                        color: "#c0392b"

                        Behavior on width {
                            NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                        }
                    }
                }

                Text {
                    text: "PERIMETER DEFENSE (RESPAWNS)"
                    color: "#f39c12"
                    font.pixelSize: 8
                    font.bold: true
                    visible: root.isLevel3 && !root.enemyDead
                }
            }
        }
    }

    // ==================== BOTTOM-RIGHT: WEAPON & AMMO DISPLAY ====================
    Rectangle {
        id: ammoCard
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.bottomMargin: 24
        anchors.rightMargin: 24
        readonly property bool hasMultipleWeapons: root.hasHeavyWeapon || root.hasShotgun
        width: (root.hasHeavyWeapon && root.hasShotgun) ? 310 : (hasMultipleWeapons ? 230 : 200)
        height: hasMultipleWeapons ? 100 : 76
        color: "#d9101216"
        border.color: root.isReloading ? "#f39c12" : (root.weaponIndex === 2 ? "#e74c3c" : (root.weaponIndex === 1 ? "#00e5ff" : "#343840"))
        border.width: 2
        radius: 0

        Column {
            anchors.fill: parent
            anchors.margins: 7
            spacing: 4

            // Top Header: Active Weapon Name & Switch Prompt
            Row {
                width: parent.width
                spacing: 6

                Text {
                    text: root.weaponName
                    color: root.weaponIndex === 2 ? "#ff5722" : (root.weaponIndex === 1 ? "#00e5ff" : "#e67e22")
                    font.pixelSize: 11
                    font.bold: true
                }

                Item { width: 1; height: 1 }

                Text {
                    text: ammoCard.hasMultipleWeapons ? "[Q / WHEEL] SWITCH" : ""
                    color: "#95a5a6"
                    font.pixelSize: 10
                    font.bold: true
                    visible: ammoCard.hasMultipleWeapons
                }
            }

            // Main Ammo Numbers & Reload State
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                // Loaded Ammo
                Text {
                    text: root.ammo.toString()
                    color: root.ammo > 0 ? (root.weaponIndex === 2 ? "#ff5722" : (root.weaponIndex === 1 ? "#00e5ff" : "#ffffff")) : "#e74c3c"
                    font.pixelSize: 24
                    font.bold: true
                }

                // Reserve Ammo
                Text {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 3
                    text: "/ " + root.reserveAmmo
                    color: "#7f8c8d"
                    font.pixelSize: 13
                    font.bold: true
                }

                Item { width: 6 }

                // Reloading Status Badge
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.isReloading ? "RELOADING..." : (root.ammo === 0 ? "PRESS R" : "")
                    color: root.isReloading ? "#f39c12" : "#e74c3c"
                    font.pixelSize: 10
                    font.bold: true
                    visible: text.length > 0
                }
            }

            // Tactical Reload Progress Bar (Synced to active weapon exact reload duration)
            Item {
                width: parent.width - 24
                height: 4
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.isReloading

                Rectangle {
                    anchors.fill: parent
                    color: "#16181d"
                    border.color: "#2c313a"
                    border.width: 1

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 0.5
                        width: Math.max(0, (parent.width - 1) * Math.min(1.0, Math.max(0.0, root.reloadProgress)))
                        color: root.weaponIndex === 2 ? "#ff5722" : (root.weaponIndex === 1 ? "#00e5ff" : "#f39c12")
                    }
                }
            }

            // Magazine Gauge: Single Shell (Shotgun), Discrete Pips (Sniper), or Segmented Bar (Plasma)
            Item {
                width: parent.width
                height: 8

                // 1. Single Shell indicator for Shotgun (maxAmmo == 1)
                Rectangle {
                    anchors.centerIn: parent
                    visible: root.maxAmmo === 1
                    width: 38
                    height: 8
                    color: root.ammo > 0 ? "#d32f2f" : "#2c3e50"
                    border.color: root.ammo > 0 ? "#ffd700" : "#1a252f"
                    border.width: 1

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 8
                        color: root.ammo > 0 ? "#ffd700" : "#1a252f"
                    }
                }

                // 2. Discrete bullet squares for Sniper Rifle (2 to 10 rounds)
                Row {
                    anchors.centerIn: parent
                    spacing: root.maxAmmo > 5 ? 3 : 4
                    visible: root.maxAmmo > 1 && root.maxAmmo <= 10

                    Repeater {
                        model: root.maxAmmo
                        Rectangle {
                            width: root.maxAmmo > 5 ? 12 : 16
                            height: 7
                            radius: 0
                            color: index < root.ammo ? "#e67e22" : "#2c3e50"
                            border.color: index < root.ammo ? "#d35400" : "#1a252f"
                            border.width: 1
                        }
                    }
                }

                // 3. Segmented Plasma Bar for Heavy Weapon (30 rounds)
                Rectangle {
                    anchors.fill: parent
                    visible: root.maxAmmo > 10
                    color: "#1a252f"
                    border.color: "#2c3e50"
                    border.width: 1

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 1
                        width: Math.max(0, (parent.width - 2) * (root.ammo / Math.max(1, root.maxAmmo)))
                        color: "#00e5ff"
                    }
                }
            }

            // Multi-Arsenal Mini-Status Bar (shows cards for all owned weapons)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                visible: ammoCard.hasMultipleWeapons

                // Slot 0: Sniper
                Rectangle {
                    width: (root.hasHeavyWeapon && root.hasShotgun) ? 94 : 102
                    height: 16
                    color: root.weaponIndex === 0 ? "#33e67e22" : "#101216"
                    border.color: root.weaponIndex === 0 ? "#e67e22" : "#2c3e50"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "1: RIFLE " + root.sniperAmmo + "/" + root.sniperReserve
                        color: root.weaponIndex === 0 ? "#ffffff" : "#7f8c8d"
                        font.pixelSize: 8
                        font.bold: true
                    }
                }

                // Slot 1: Plasma (if owned)
                Rectangle {
                    visible: root.hasHeavyWeapon
                    width: (root.hasHeavyWeapon && root.hasShotgun) ? 94 : 102
                    height: 16
                    color: root.weaponIndex === 1 ? "#3300e5ff" : "#101216"
                    border.color: root.weaponIndex === 1 ? "#00e5ff" : "#2c3e50"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "2: PLASMA " + root.heavyAmmo + "/" + root.heavyReserve
                        color: root.weaponIndex === 1 ? "#ffffff" : "#7f8c8d"
                        font.pixelSize: 8
                        font.bold: true
                    }
                }

                // Slot 2: Shotgun (if owned)
                Rectangle {
                    visible: root.hasShotgun
                    width: (root.hasHeavyWeapon && root.hasShotgun) ? 94 : 102
                    height: 16
                    color: root.weaponIndex === 2 ? "#33ff5722" : "#101216"
                    border.color: root.weaponIndex === 2 ? "#ff5722" : "#2c3e50"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "3: SHOTGUN " + root.shotgunAmmo + "/" + root.shotgunReserve
                        color: root.weaponIndex === 2 ? "#ffffff" : "#7f8c8d"
                        font.pixelSize: 8
                        font.bold: true
                    }
                }
            }
        }
    }

    // ==================== CENTER: PIXEL CROSSHAIR ====================
    Item {
        id: crosshair
        anchors.centerIn: parent
        width: 24
        height: 24
        visible: !root.isScoped // Hidden when zoomed into the sniper scope

        // Center Pixel Dot
        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: 2
            color: "#ffffff"
        }

        // Top tick
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.verticalCenter
            anchors.bottomMargin: 4
            width: 2
            height: 6
            color: "#ffffff"
        }

        // Bottom tick
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.verticalCenter
            anchors.topMargin: 4
            width: 2
            height: 6
            color: "#ffffff"
        }

        // Left tick
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.horizontalCenter
            anchors.rightMargin: 4
            width: 6
            height: 2
            color: "#ffffff"
        }

        // Right tick
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.horizontalCenter
            anchors.leftMargin: 4
            width: 6
            height: 2
            color: "#ffffff"
        }
    }

    // ==================== CENTER: SCOPED RED AIM POINT (+) ====================
    Item {
        id: scopedAimPoint
        anchors.centerIn: parent
        width: 24
        height: 24
        visible: root.isScoped // Active when right-clicking to aim/scope

        // Center red precision dot
        Rectangle {
            anchors.centerIn: parent
            width: 4
            height: 4
            color: "#ff0033"
            radius: 2
        }

        // Horizontal red cross tick (+)
        Rectangle {
            anchors.centerIn: parent
            width: 16
            height: 2
            color: "#ff0033"
        }

        // Vertical red cross tick (+)
        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: 16
            color: "#ff0033"
        }
    }

    // ==================== CENTER: HIT NOTIFICATION FEEDBACK ====================
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -65
        text: root.hitFeedbackText
        color: root.hitFeedbackColor
        font.pixelSize: 16
        font.bold: true
        visible: text.length > 0
    }

    // ==================== CENTER-LOWER: CONTEXTUAL DOOR INTERACTION PROMPT ====================
    Rectangle {
        id: doorPromptBanner
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 72
        width: doorPromptText.implicitWidth + 28
        height: 30
        visible: root.interactionPrompt.length > 0
        color: "#e6101216"
        border.width: 1
        border.color: {
            if (root.interactionPrompt.indexOf("[LOCKED]") !== -1)
                return "#e74c3c"
            if (root.interactionPrompt.indexOf("OBSTRUCTED") !== -1)
                return "#e67e22"
            if (root.interactionPrompt.indexOf("EXTRACTION AVAILABLE") !== -1)
                return "#2ecc71"
            return "#00e5ff"
        }
        radius: 0

        Text {
            id: doorPromptText
            anchors.centerIn: parent
            text: root.interactionPrompt
            color: {
                if (root.interactionPrompt.indexOf("[LOCKED]") !== -1)
                    return "#ff7675"
                if (root.interactionPrompt.indexOf("OBSTRUCTED") !== -1)
                    return "#f39c12"
                if (root.interactionPrompt.indexOf("EXTRACTION AVAILABLE") !== -1)
                    return "#2ecc71"
                return "#ffffff"
            }
            font.pixelSize: 12
            font.bold: true
            font.letterSpacing: 1
        }
    }

    // ==================== LEVEL 3: COOLING VENTS STATUS BADGE (STAGE V7) ====================
    Rectangle {
        id: ventsStatusCard
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 68
        width: ventsRow.width + 24
        height: 38
        color: "#e6101216"
        border.color: (root.totalVents - root.activeVents === root.totalVents) ? "#2ecc71" : "#00e5ff"
        border.width: 1
        radius: 0
        visible: root.isLevel3

        Row {
            id: ventsRow
            anchors.centerIn: parent
            spacing: 12

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                color: (root.totalVents - root.activeVents === root.totalVents) ? "#2ecc71" : "#00e5ff"
            }

            Text {
                text: "COOLING VENTS DESTROYED: " + (root.totalVents - root.activeVents) + "/" + root.totalVents + " (DESTROY ALL 4 TO OVERLOAD CORE)"
                color: "#ffffff"
                font.pixelSize: 12
                font.bold: true
                font.letterSpacing: 1
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Repeater {
                    model: root.totalVents
                    Rectangle {
                        width: 12
                        height: 12
                        color: index < (root.totalVents - root.activeVents) ? "#2ecc71" : "#ff3d00"
                        border.color: "#ffffff"
                        border.width: 1
                    }
                }
            }
        }
    }

    // ==================== BOTTOM-CENTER: OBJECTIVE BANNER ====================
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 24
        width: objRow.width + 28
        height: 36
        color: "#e6101216"
        border.color: "#343840"
        border.width: 1
        radius: 0
        visible: root.objectiveText.length > 0

        Row {
            id: objRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                color: "#e67e22"
            }

            Text {
                text: root.objectiveText
                color: "#ffffff"
                font.pixelSize: 12
                font.bold: true
            }
        }
    }

    // ==================== BOTTOM-LEFT: INVENTORY HOTBAR (STAGE 11) ====================
    Rectangle {
        id: inventoryCard
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: 24
        anchors.leftMargin: 24
        width: 290
        height: 64
        color: "#d9101216"
        border.color: "#343840"
        border.width: 2
        radius: 0

        Column {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 4

            Row {
                width: parent.width
                Text {
                    text: "INVENTORY / RECOVERY [KEYS 1, 2, 3]"
                    color: "#95a5a6"
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                // Slot 1: Food Pack (+20 HP)
                Rectangle {
                    width: 88
                    height: 36
                    color: root.foodPacks > 0 ? "#202820" : "#1a1c20"
                    border.color: root.foodPacks > 0 ? "#27ae60" : "#343840"
                    border.width: 1

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: "[1]"
                            color: "#f39c12"
                            font.pixelSize: 10
                            font.bold: true
                        }

                        Column {
                            spacing: 1
                            Text {
                                text: "FOOD +20"
                                color: root.foodPacks > 0 ? "#ffffff" : "#636e72"
                                font.pixelSize: 9
                                font.bold: true
                            }
                            Text {
                                text: "x" + root.foodPacks
                                color: root.foodPacks > 0 ? "#2ecc71" : "#7f8c8d"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                    }
                }

                // Slot 2: Bandage (+30 HP)
                Rectangle {
                    width: 88
                    height: 36
                    color: root.bandages > 0 ? "#1c2430" : "#1a1c20"
                    border.color: root.bandages > 0 ? "#2980b9" : "#343840"
                    border.width: 1

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: "[2]"
                            color: "#3498db"
                            font.pixelSize: 10
                            font.bold: true
                        }

                        Column {
                            spacing: 1
                            Text {
                                text: "BANDAGE +30"
                                color: root.bandages > 0 ? "#ffffff" : "#636e72"
                                font.pixelSize: 9
                                font.bold: true
                            }
                            Text {
                                text: "x" + root.bandages
                                color: root.bandages > 0 ? "#3498db" : "#7f8c8d"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                    }
                }

                // Slot 3: Medkit (+50 HP)
                Rectangle {
                    width: 88
                    height: 36
                    color: root.medkits > 0 ? "#2e1c24" : "#1a1c20"
                    border.color: root.medkits > 0 ? "#e74c3c" : "#343840"
                    border.width: 1

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: "[3]"
                            color: "#e74c3c"
                            font.pixelSize: 10
                            font.bold: true
                        }

                        Column {
                            spacing: 1
                            Text {
                                text: "MEDKIT +50"
                                color: root.medkits > 0 ? "#ffffff" : "#636e72"
                                font.pixelSize: 9
                                font.bold: true
                            }
                            Text {
                                text: "x" + root.medkits
                                color: root.medkits > 0 ? "#e74c3c" : "#7f8c8d"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== EXIT ELEVATOR KEYPAD MODAL (LEVEL 1) ====================
    Rectangle {
        id: exitKeypadOverlay
        anchors.fill: parent
        color: "#d9000000"
        visible: root.levelManagerRef ? root.levelManagerRef.keypadVisible : false
        z: 999

        property string enteredCode: ""

        onVisibleChanged: {
            if (visible) {
                enteredCode = ""
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {} // Block game input
        }

        Rectangle {
            anchors.centerIn: parent
            width: 380
            height: 480
            color: "#161922"
            border.color: "#00e5ff"
            border.width: 2

            Column {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "SECURITY OVERRIDE TERMINAL"
                    color: "#00e5ff"
                    font.pixelSize: 15
                    font.bold: true
                    font.letterSpacing: 2
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "ENTER 4-DIGIT CODE (K1 - K2 - K3 - K4)"
                    color: "#95a5a6"
                    font.pixelSize: 11
                    font.bold: true
                }

                // Digits Display
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    Repeater {
                        model: 4
                        Rectangle {
                            width: 54
                            height: 60
                            color: "#0d0f14"
                            border.color: (index < exitKeypadOverlay.enteredCode.length) ? "#2ecc71" : "#34495e"
                            border.width: 2

                            Text {
                                anchors.centerIn: parent
                                text: (index < exitKeypadOverlay.enteredCode.length)
                                      ? exitKeypadOverlay.enteredCode.charAt(index)
                                      : "_"
                                color: (index < exitKeypadOverlay.enteredCode.length) ? "#2ecc71" : "#7f8c8d"
                                font.pixelSize: 28
                                font.bold: true
                            }
                        }
                    }
                }

                // Numeric Keypad Grid (1-9, CLR, 0, ENTER)
                Grid {
                    anchors.horizontalCenter: parent.horizontalCenter
                    columns: 3
                    spacing: 8

                    Repeater {
                        model: [
                            "1", "2", "3",
                            "4", "5", "6",
                            "7", "8", "9",
                            "CLR", "0", "OK"
                        ]

                        Rectangle {
                            width: 80
                            height: 48
                            color: keyMouse.pressed ? "#00e5ff" : (modelData === "OK" ? "#1e4d2b" : (modelData === "CLR" ? "#4a1c1c" : "#222733"))
                            border.color: modelData === "OK" ? "#2ecc71" : (modelData === "CLR" ? "#e74c3c" : "#3e4756")
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: keyMouse.pressed ? "#000000" : (modelData === "OK" ? "#2ecc71" : (modelData === "CLR" ? "#e74c3c" : "#ffffff"))
                                font.pixelSize: 16
                                font.bold: true
                            }

                            MouseArea {
                                id: keyMouse
                                anchors.fill: parent
                                onClicked: {
                                    if (modelData === "CLR") {
                                        exitKeypadOverlay.enteredCode = ""
                                    } else if (modelData === "OK") {
                                        if (root.levelManagerRef && exitKeypadOverlay.enteredCode.length === 4) {
                                            root.levelManagerRef.submitOverrideCode(exitKeypadOverlay.enteredCode)
                                        }
                                    } else {
                                        if (exitKeypadOverlay.enteredCode.length < 4) {
                                            exitKeypadOverlay.enteredCode += modelData
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Cancel Button
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 256
                    height: 36
                    color: cancelMouse.pressed ? "#34495e" : "#1a1e28"
                    border.color: "#7f8c8d"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "ABORT / CLOSE [ESC]"
                        color: "#bdc3c7"
                        font.pixelSize: 12
                        font.bold: true
                    }

                    MouseArea {
                        id: cancelMouse
                        anchors.fill: parent
                        onClicked: {
                            if (root.levelManagerRef) {
                                root.levelManagerRef.closeExitKeypad()
                            }
                        }
                    }
                }
            }
        }
    }
}
