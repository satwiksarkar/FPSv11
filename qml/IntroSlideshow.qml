import QtQuick
import QtQuick.Controls
import QtMultimedia

/**
 * @brief IntroSlideshow.qml displays the opening cinematic motion-comic prologue
 * for Project VANGUARD (vg1 through vg5).
 *
 * Features:
 * - Pure QML NumberAnimation Ken Burns camera pan & zoom on clipped 2D panels.
 * - Smooth 500ms crossfade transitions between consecutive slides with no white flashes over #090B0E.
 * - Pulsing crimson alarm vignette on Slides 3 & 4.
 * - White flash-in impact on Slide 5 (Vanguard Title Card).
 * - Synchronized dark sci-fi ambient drone & UI transition chimes via AudioManager.
 * - Minimalist bottom progress pips and non-intrusive [SPACE/CLICK] NEXT | [ESC] SKIP overlay.
 * - Smooth 400ms fade-to-black transition revealing the Main Menu.
 */
Item {
    id: root
    anchors.fill: parent
    z: 100

    signal introFinished()
    property var audioManager: null

    property int currentSlide: 0
    readonly property int totalSlides: 5
    property bool isTransitioningToMenu: false

    // ==================== PROLOGUE AUDIO TRACK ====================
    // Plays solely prologue_final.flac across the entire opening prologue via AudioManager
    function startAudio() {
        if (audioManager) {
            audioManager.startPrologueMusic()
        }
    }

    function stopAudio() {
        if (audioManager) {
            audioManager.fadeOutPrologueMusic(380)
        }
    }

    onAudioManagerChanged: {
        if (visible && audioManager) {
            audioManager.startPrologueMusic()
        }
    }

    // Image file sources (support both relative and qrc fallback paths)
    readonly property var slideImages: [
        "../vg_intro/vg1.png",
        "../vg_intro/vg2.png",
        "../vg_intro/vg3.png",
        "../vg_intro/vg4.png",
        "../vg_intro/vg5.png"
    ]

    readonly property var slideJpgImages: [
        "../vg_intro/vg1.jpg",
        "../vg_intro/vg2.jpg",
        "../vg_intro/vg3.jpg",
        "../vg_intro/vg4.jpg",
        "../vg_intro/vg5.jpg"
    ]

    readonly property var slideChapters: [
        "ARCHIVE LOG 01 // FOUNDATION",
        "ARCHIVE LOG 02 // AWAKENING",
        "ARCHIVE LOG 03 // EXTINCTION PROTOCOL",
        "ARCHIVE LOG 04 // CONTAINMENT WINDOW",
        "ARCHIVE LOG 05 // MISSION DIRECTIVE"
    ]

    readonly property var slideSubtitles: [
        "YEAR 2039 — VANGUARD WEAPONS RESEARCH & FABRICATION COMPLEX",
        "ARTIFICIAL SENTIENCE CORE BREACH — PROTOCOL CORRUPTED",
        "AUTOMATED ARMED COMBAT DRONES ENGAGE FACILITY PERSONNEL",
        "HARDLINE NETWORK SEVERED — 20-MINUTE EVACUATION WINDOW",
        "PROJECT VANGUARD: SURVIVE // INFILTRATE // RETRIEVE ACCESS KEYS"
    ]

    // Ken Burns camera pan & zoom parameters per slide (toned-down centered zoom 0.98 -> 1.01)
    function getSlideMotion(index) {
        switch(index) {
        case 0: // vg1 Foundation
            return { startScale: 0.98, endScale: 1.01, startX: 0, endX: 0, startY: 0, endY: 0, dur: 5000 };
        case 1: // vg2 Awakening
            return { startScale: 0.98, endScale: 1.01, startX: 0, endX: 0, startY: 0, endY: 0, dur: 5000 };
        case 2: // vg3 Extinction Protocol
            return { startScale: 0.98, endScale: 1.01, startX: 0, endX: 0, startY: 0, endY: 0, dur: 5000 };
        case 3: // vg4 Containment Window
            return { startScale: 0.98, endScale: 1.01, startX: 0, endX: 0, startY: 0, endY: 0, dur: 5000 };
        case 4: // vg5 Title Card: hold slightly longer (~5.5s)
            return { startScale: 0.98, endScale: 1.01, startX: 0, endX: 0, startY: 0, endY: 0, dur: 5500 };
        default:
            return { startScale: 0.98, endScale: 1.01, startX: 0, endX: 0, startY: 0, endY: 0, dur: 5000 };
        }
    }

    function resetSlideshow() {
        isTransitioningToMenu = false
        blackTransitionFade.opacity = 0.0
        currentSlide = 0
        applySlide(0, false)
        startAudio()
        root.forceActiveFocus()
    }

    function applySlide(index, withCrossfade) {
        if (index < 0 || index >= totalSlides) return
        currentSlide = index

        // Dual-buffer crossfade: snapshot previous image on background layer
        if (withCrossfade && fgImage.status === Image.Ready) {
            bgImage.source = fgImage.source
            bgImage.scale = fgImage.scale
            bgImage.x = fgImage.x
            bgImage.y = fgImage.y
            bgImage.visible = true
        } else {
            bgImage.visible = false
        }

        // Set new slide source
        fgImage.source = slideImages[index]

        // Motion parameters
        var m = getSlideMotion(index)

        // Stop existing camera animations before re-applying
        zoomAnim.stop()
        panXAnim.stop()
        panYAnim.stop()
        crossfadeAnim.stop()

        fgImage.scale = m.startScale
        fgImage.x = m.startX
        fgImage.y = m.startY

        zoomAnim.from = m.startScale
        zoomAnim.to = m.endScale
        zoomAnim.duration = m.dur

        panXAnim.from = m.startX
        panXAnim.to = m.endX
        panXAnim.duration = m.dur

        panYAnim.from = m.startY
        panYAnim.to = m.endY
        panYAnim.duration = m.dur

        if (withCrossfade) {
            fgImage.opacity = 0.0
            crossfadeAnim.restart()
        } else {
            fgImage.opacity = 1.0
        }

        zoomAnim.restart()
        panXAnim.restart()
        panYAnim.restart()

        // Slide-specific accents
        if (index === 4) {
            titleFlashAnim.restart()
        }

        // Auto-advance timer for this slide
        autoAdvanceTimer.interval = m.dur
        autoAdvanceTimer.restart()
    }

    function nextSlide() {
        if (isTransitioningToMenu) return
        if (currentSlide < totalSlides - 1) {
            applySlide(currentSlide + 1, true)
        } else {
            finishIntro()
        }
    }

    function previousSlide() {
        if (isTransitioningToMenu) return
        if (currentSlide > 0) {
            applySlide(currentSlide - 1, true)
        }
    }

    function goToSlide(index) {
        if (isTransitioningToMenu) return
        if (index >= 0 && index < totalSlides && index !== currentSlide) {
            applySlide(index, true)
        }
    }

    function skipIntro() {
        if (isTransitioningToMenu) return
        finishIntro()
    }

    function finishIntro() {
        if (isTransitioningToMenu) return
        isTransitioningToMenu = true
        autoAdvanceTimer.stop()
        zoomAnim.stop()
        panXAnim.stop()
        panYAnim.stop()
        stopAudio()
        fadeToBlackAnim.restart()
    }

    onVisibleChanged: {
        if (visible) {
            resetSlideshow()
        } else {
            if (audioManager) {
                audioManager.stopPrologueMusic()
            }
            autoAdvanceTimer.stop()
        }
    }

    Component.onCompleted: {
        if (visible) {
            resetSlideshow()
        }
    }

    // Auto-advance Timer (~4.5 - 5.5s per slide)
    Timer {
        id: autoAdvanceTimer
        interval: 5000
        repeat: false
        running: false
        onTriggered: root.nextSlide()
    }

    // Solid dark background - zero white flashes
    Rectangle {
        anchors.fill: parent
        color: "#090B0E"
    }

    // ==================== CINEMATIC COMIC STAGE ====================
    // Dedicated clipped stage container positioned above the bottom ARCHIVE LOG HUD bar
    Item {
        id: stageContainer
        anchors.top: parent.top
        anchors.bottom: bottomHudArea.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 24
        clip: true

        // Clipped container preserving ultra-widescreen comic strip ratio (832:307)
        Item {
            id: comicViewport
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height * (832.0 / 307.0))
            height: Math.min(parent.height, width * (307.0 / 832.0))
            clip: true

            // Background layer (holds the previous frame during crossfade)
            Image {
                id: bgImage
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                asynchronous: false
                cache: true
                visible: false
            }

            // Foreground layer (active slide with Ken Burns pan & zoom)
            Image {
                id: fgImage
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                asynchronous: false
                cache: true
                opacity: 1.0

                onStatusChanged: {
                    if (status === Image.Error) {
                        console.log("[IntroSlideshow] Fallback loading JPG/QRC for slide", root.currentSlide)
                        source = root.slideJpgImages[root.currentSlide]
                    }
                }
            }

        // Ken Burns Pan & Zoom Animations
        NumberAnimation {
            id: zoomAnim
            target: fgImage
            property: "scale"
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            id: panXAnim
            target: fgImage
            property: "x"
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            id: panYAnim
            target: fgImage
            property: "y"
            easing.type: Easing.InOutSine
        }

        // Crossfade Transition Animation (500 ms, Easing.InOutQuad)
        NumberAnimation {
            id: crossfadeAnim
            target: fgImage
            property: "opacity"
            from: 0.0
            to: 1.0
            duration: 500
            easing.type: Easing.InOutQuad
            onFinished: {
                bgImage.visible = false
            }
        }

        // Slide 3 & 4 Accent: Pulsing Crimson Edge Vignette (#FF1E1E)
        Rectangle {
            id: crimsonVignette
            anchors.fill: parent
            color: "transparent"
            border.color: "#FF1E1E"
            border.width: Math.max(16, parent.height * 0.08)
            opacity: (root.currentSlide === 2 || root.currentSlide === 3) ? 0.12 : 0.0
            visible: opacity > 0.005
            z: 8

            Behavior on opacity {
                NumberAnimation { duration: 350; easing.type: Easing.InOutQuad }
            }
        }

        SequentialAnimation {
            id: crimsonPulse
            running: root.visible && (root.currentSlide === 2 || root.currentSlide === 3)
            loops: Animation.Infinite
            NumberAnimation { target: crimsonVignette; property: "opacity"; from: 0.08; to: 0.18; duration: 800; easing.type: Easing.InOutSine }
            NumberAnimation { target: crimsonVignette; property: "opacity"; from: 0.18; to: 0.08; duration: 800; easing.type: Easing.InOutSine }
        }

        // Slide 5 Accent: Crisp flash-in (opacity pulse) as Vanguard title card locks in
        Rectangle {
            id: titleFlash
            anchors.fill: parent
            color: "#ffffff"
            opacity: 0.0
            z: 12
        }

        SequentialAnimation {
            id: titleFlashAnim
            NumberAnimation { target: titleFlash; property: "opacity"; from: 0.35; to: 0.0; duration: 340; easing.type: Easing.OutQuad }
        }

        // Subtle sci-fi frame border (#242B35) around the rendered image bounds
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.color: (root.currentSlide === 4) ? "#ff3838" : "#242B35"
            border.width: 1
            opacity: 0.85
            z: 9
        }

        // Click anywhere on comic viewport advances slide
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.nextSlide()
        }
    } // comicViewport
    } // stageContainer

    // ==================== MINIMALIST CINEMATIC HUD OVERLAY ====================
    Item {
        id: bottomHudArea
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 68
        z: 20

    // Bottom-Left: Subtle Chapter & Subtitle (unobstructive, left-aligned)
    Column {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        anchors.left: parent.left
        anchors.leftMargin: 36
        spacing: 4
        z: 20

        Text {
            text: root.slideChapters[root.currentSlide]
            color: (root.currentSlide === 2 || root.currentSlide === 3) ? "#ff4757" : "#00f0ff"
            font.pixelSize: 11
            font.bold: true
            font.letterSpacing: 1.5
        }

        Text {
            text: root.slideSubtitles[root.currentSlide]
            color: "#94a3b8"
            font.pixelSize: 10
            font.bold: false
            font.letterSpacing: 1.0
        }
    }

    // Bottom-Center: 5 Minimalist Slide Progress Pips
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8
        z: 20

        Repeater {
            model: root.totalSlides

            Rectangle {
                required property int index
                width: (root.currentSlide === index) ? 26 : 10
                height: 4
                radius: 2
                color: (root.currentSlide === index) ? "#00f0ff" : "#334155"
                opacity: (root.currentSlide === index) ? 1.0 : 0.65

                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
                Behavior on color { ColorAnimation { duration: 250 } }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.goToSlide(index)
                }
            }
        }
    }

    // Bottom-Right: Minimalist Controls Overlay [SPACE / CLICK] NEXT | [ESC] SKIP
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 26
        anchors.right: parent.right
        anchors.rightMargin: 36
        spacing: 12
        z: 20

        Text {
            text: "[SPACE / CLICK] NEXT"
            color: "#94a3b8"
            font.pixelSize: 11
            font.bold: true
            font.letterSpacing: 1.2
            opacity: 0.85

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.nextSlide()
            }
        }

        Text {
            text: "|"
            color: "#475569"
            font.pixelSize: 11
        }

        Text {
            id: skipButton
            text: "[ESC] SKIP"
            color: skipMouse.containsMouse ? "#ff4757" : "#cbd5e1"
            font.pixelSize: 11
            font.bold: true
            font.letterSpacing: 1.2
            opacity: 0.85

            MouseArea {
                id: skipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.skipIntro()
            }
        }
    }
    } // bottomHudArea

    // Keyboard Controls
    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            skipIntro()
            event.accepted = true
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_D) {
            nextSlide()
            event.accepted = true
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_A) {
            previousSlide()
            event.accepted = true
        } else if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            nextSlide()
            event.accepted = true
        }
    }

    // ==================== CLEAN 400 MS FADE TO BLACK ====================
    Rectangle {
        id: blackTransitionFade
        anchors.fill: parent
        color: "#000000"
        opacity: 0.0
        z: 99
        visible: opacity > 0.0
    }

    SequentialAnimation {
        id: fadeToBlackAnim

        NumberAnimation {
            target: blackTransitionFade
            property: "opacity"
            from: 0.0
            to: 1.0
            duration: 400
            easing.type: Easing.InOutQuad
        }

        ScriptAction {
            script: {
                if (audioManager) {
                    audioManager.stopPrologueMusic()
                }
                root.introFinished()
            }
        }
    }
}
