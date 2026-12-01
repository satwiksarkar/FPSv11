import QtQuick

/**
 * @brief LevelBriefingOverlay.qml renders a full-screen, skippable tactical
 * briefing slideshow before Level 1 (4 slides), Level 2 (1 slide), and Level 3 (1 slide).
 *
 * Uses Image.PreserveAspectFit over solid #000000 so 16:9 callouts and bottom
 * objective text are never cropped or stretched.
 */
Rectangle {
    id: root
    anchors.fill: parent
    color: "#000000"
    z: 150
    focus: visible

    property int currentLevel: 1
    property int currentSlide: 0
    property var slides: []

    signal briefingFinished()

    function slidesForLevel(levelNumber) {
        if (levelNumber === 1) {
            return [
                "../assets/level_intro/level 1/1.png",
                "../assets/level_intro/level 1/2.png",
                "../assets/level_intro/level 1/3.png",
                "../assets/level_intro/level 1/4.png"
            ]
        } else if (levelNumber === 2) {
            return ["../assets/level_intro/level 2.png"]
        } else if (levelNumber === 3) {
            return ["../assets/level_intro/level 3.png"]
        }
        return []
    }

    function fallbackFileUrl(src) {
        if (!src) return ""
        return src.replace("../assets/", "file:assets/")
    }

    function startForLevel(levelNumber) {
        var list = slidesForLevel(levelNumber)
        currentLevel = levelNumber
        slides = list
        currentSlide = 0
        if (list.length === 0) {
            briefingFinished()
            return
        }
        applySlideSource(0, false)
        root.forceActiveFocus()
    }

    function applySlideSource(index, withFade) {
        if (index < 0 || index >= slides.length) return
        currentSlide = index
        fadeInAnim.stop()
        if (withFade) {
            slideImage.opacity = 0.0
            slideImage.source = slides[index]
            fadeInAnim.restart()
        } else {
            slideImage.opacity = 1.0
            slideImage.source = slides[index]
        }
    }

    function nextSlide() {
        if (!root.visible) return
        if (currentSlide + 1 < slides.length) {
            applySlideSource(currentSlide + 1, true)
        } else {
            finishBriefing()
        }
    }

    function previousSlide() {
        if (!root.visible) return
        if (currentSlide > 0) {
            applySlideSource(currentSlide - 1, true)
        }
    }

    function skipBriefing() {
        if (!root.visible) return
        finishBriefing()
    }

    function finishBriefing() {
        fadeInAnim.stop()
        briefingFinished()
    }

    Keys.onPressed: function(event) {
        if (!root.visible) return
        if (event.key === Qt.Key_Escape) {
            skipBriefing()
        } else if (event.key === Qt.Key_Left) {
            previousSlide()
        } else if (event.key === Qt.Key_Space ||
                   event.key === Qt.Key_Return ||
                   event.key === Qt.Key_Enter ||
                   event.key === Qt.Key_Right) {
            nextSlide()
        }
        event.accepted = true
    }

    Image {
        id: slideImage
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        asynchronous: false
        smooth: true
        mipmap: true
        cache: true
        onStatusChanged: {
            if (status === Image.Error && source.toString().indexOf("../assets/") !== -1) {
                source = root.fallbackFileUrl(source.toString())
            }
        }
    }

    NumberAnimation {
        id: fadeInAnim
        target: slideImage
        property: "opacity"
        from: 0.0
        to: 1.0
        duration: 180
        easing.type: Easing.OutCubic
    }

    // Left click anywhere on the slide advances (or deploys on final slide)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.ArrowCursor
        onClicked: root.nextSlide()
    }

    // Minimal top-right indicator (keeps bottom objective callouts completely unobstructed)
    Rectangle {
        id: cornerPrompt
        z: 10
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 18
        width: promptRow.implicitWidth + 24
        height: 30
        color: "#CC07090D"
        border.color: "#2C3542"
        border.width: 1

        Row {
            id: promptRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.slides.length > 1
                text: "SLIDE " + (root.currentSlide + 1) + " / " + root.slides.length + "  •"
                color: "#E2E8F0"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (root.slides.length > 1 && root.currentSlide < root.slides.length - 1)
                      ? "[SPACE / CLICK] NEXT  •"
                      : "[SPACE / CLICK] DEPLOY  •"
                color: "#94A3B8"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: skipLabel.implicitWidth + 12
                height: 22
                color: skipArea.containsMouse ? "#33E74C3C" : "transparent"
                border.color: skipArea.containsMouse ? "#E74C3C" : "transparent"
                border.width: 1

                Text {
                    id: skipLabel
                    anchors.centerIn: parent
                    text: "[ESC] SKIP"
                    color: skipArea.containsMouse ? "#FFFFFF" : "#F39C12"
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1
                }

                MouseArea {
                    id: skipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.skipBriefing()
                }
            }
        }
    }
}
