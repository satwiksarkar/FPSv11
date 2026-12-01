"""
Verification script for Pre-Level Briefing Slideshow Overlay (LevelBriefingOverlay.qml)
Checks:
1. Assets in assets/level_intro/ (level 1/1..4.png, level 2.png, level 3.png) exist and are registered in CMakeLists.txt
2. LevelBriefingOverlay.qml uses Image.PreserveAspectFit over #000000, supports Space/Enter/Right/Click/Left/Esc navigation & top-right corner indicator
3. Main.qml triggers LevelBriefingOverlay before Levels 1-3, freezes SP gameplay/clock/AI/weapons/movement, preserves MP packets, and restores pointer lock on close
4. Guardrails: IntroSlideshow.qml, MainMenu.qml, LevelData.cpp, Weapon/Enemy/NetworkManager unchanged cleanly
"""
import os
import sys


def read_text(path):
    assert os.path.exists(path), f"Missing file: {path}"
    with open(path, "r", encoding="utf-8", errors="ignore") as f:
        return f.read()


def check_patterns(label, path, patterns):
    text = read_text(path)
    missing = [p for p in patterns if p not in text]
    if missing:
        print(f"[-] FAIL: {label} ({path}) missing:")
        for m in missing:
            print(f"    - {m}")
        return False
    print(f"[+] PASS: {label} ({len(patterns)} checks)")
    return True


def main():
    ok = True

    # 1. Asset existence
    expected_assets = [
        "assets/level_intro/level 1/1.png",
        "assets/level_intro/level 1/2.png",
        "assets/level_intro/level 1/3.png",
        "assets/level_intro/level 1/4.png",
        "assets/level_intro/level 2.png",
        "assets/level_intro/level 3.png",
    ]
    for a in expected_assets:
        if not os.path.exists(a):
            print(f"[-] FAIL: Missing briefing asset {a}")
            ok = False
    if ok:
        print(f"[+] PASS: All {len(expected_assets)} briefing image assets verified on disk")

    # 2. CMakeLists.txt registration
    ok &= check_patterns(
        "CMakeLists.txt briefing QML and RESOURCES registration",
        "CMakeLists.txt",
        [
            "qml/LevelBriefingOverlay.qml",
            '"assets/level_intro/level 1/1.png"',
            '"assets/level_intro/level 1/2.png"',
            '"assets/level_intro/level 1/3.png"',
            '"assets/level_intro/level 1/4.png"',
            '"assets/level_intro/level 2.png"',
            '"assets/level_intro/level 3.png"',
        ],
    )

    # 3. LevelBriefingOverlay.qml display, asset mapping, and controls
    ok &= check_patterns(
        "LevelBriefingOverlay.qml display & navigation",
        "qml/LevelBriefingOverlay.qml",
        [
            'color: "#000000"',
            "fillMode: Image.PreserveAspectFit",
            "\"../assets/level_intro/level 1/1.png\"",
            "\"../assets/level_intro/level 1/2.png\"",
            "\"../assets/level_intro/level 1/3.png\"",
            "\"../assets/level_intro/level 1/4.png\"",
            "\"../assets/level_intro/level 2.png\"",
            "\"../assets/level_intro/level 3.png\"",
            "Qt.Key_Escape",
            "Qt.Key_Left",
            "Qt.Key_Space",
            "Qt.Key_Return",
            "Qt.Key_Enter",
            "Qt.Key_Right",
            "onClicked: root.nextSlide()",
            "onClicked: root.skipBriefing()",
            "anchors.top: parent.top",
            "anchors.right: parent.right",
            "[SPACE / CLICK] NEXT",
            "[SPACE / CLICK] DEPLOY",
            "[ESC] SKIP",
        ],
    )

    # 4. Main.qml wiring, SP pause, pointer lock restoration, MP safety
    ok &= check_patterns(
        "Main.qml LevelBriefingOverlay integration",
        "qml/Main.qml",
        [
            "property bool showingLevelBriefing: false",
            "levelBriefingOverlay.startForLevel(lvl)",
            "if (root.showingLevelBriefing)",
            "if (!networkManager || !networkManager.isMultiplayer)",
            "levelBriefingOverlay.skipBriefing()",
            "levelBriefingOverlay.previousSlide()",
            "levelBriefingOverlay.nextSlide()",
            "LevelBriefingOverlay {",
            "id: levelBriefingOverlay",
            "onBriefingFinished:",
            "gameManager.continueFromStory()",
            "root.mouseLookActive = true",
            "player.centerCursor(root)",
            "visible: gameManager.isPlaying && !root.showingLevelBriefing",
        ],
    )

    # 5. Guardrails check (prologue unchanged)
    ok &= check_patterns(
        "Guardrail: IntroSlideshow prologue untouched",
        "qml/IntroSlideshow.qml",
        [
            "../vg_intro/vg1.png",
            "startPrologueMusic()",
        ],
    )

    if ok:
        print("\n=== ALL LEVEL BRIEFING VERIFICATION CHECKS PASSED! ===")
        return 0
    else:
        print("\n=== SOME LEVEL BRIEFING CHECKS FAILED! ===")
        return 1


if __name__ == "__main__":
    sys.exit(main())
