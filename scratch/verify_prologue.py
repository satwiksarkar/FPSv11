import os
import sys

def check_file(path, required_patterns, name):
    if not os.path.exists(path):
        print(f"[-] MISSING FILE: {path}")
        return False
    with open(path, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()
    missing = [p for p in required_patterns if p not in content]
    if missing:
        print(f"[-] {name} FAILED: Missing patterns:")
        for m in missing:
            print(f"    - {m}")
        return False
    print(f"[+] {name} PASSED ({len(required_patterns)} assertions)")
    return True

def main():
    success = True

    # 1. IntroSlideshow.qml
    intro_patterns = [
        "getSlideMotion",
        "zoomAnim",
        "panXAnim",
        "panYAnim",
        "Easing.InOutSine",
        "crossfadeAnim",
        "Easing.InOutQuad",
        "#090B0E",
        "crimsonVignette",
        "#FF1E1E",
        "crimsonPulse",
        "titleFlash",
        "titleFlashAnim",
        "audioManager.playAmbient(3)",
        "audioManager.playSound(\"pickup\")",
        "audioManager.playSound(\"enemy_hit\")",
        "stopAudio",
        "audioManager.stopAmbient()",
        "[SPACE / CLICK] NEXT",
        "[ESC] SKIP",
        "Repeater {",
        "model: root.totalSlides",
        "blackTransitionFade",
        "fadeToBlackAnim",
        "duration: 400"
    ]
    if not check_file("qml/IntroSlideshow.qml", intro_patterns, "IntroSlideshow.qml"):
        success = False

    # 2. Main.qml startup & flow
    main_patterns = [
        "property bool showingPrologue: true",
        "visible: root.showingPrologue",
        "visible: gameManager.isMainMenu && !root.showingPrologue",
        "introSlideshow.resetSlideshow()",
        "if (root.showingPrologue) {",
        "introSlideshow.skipIntro()",
        "introSlideshow.nextSlide()",
        "introSlideshow.previousSlide()"
    ]
    if not check_file("qml/Main.qml", main_patterns, "Main.qml"):
        success = False

    # 3. MainMenu.qml
    menu_patterns = [
        "REPLAY PROLOGUE",
        "root.startPrologueRequested()"
    ]
    if not check_file("qml/MainMenu.qml", menu_patterns, "MainMenu.qml"):
        success = False

    # 4. Check vg images (both .png and .jpg exist)
    for i in range(1, 6):
        png_path = f"vg_intro/vg{i}.png"
        jpg_path = f"vg_intro/vg{i}.jpg"
        if not os.path.exists(png_path) or not os.path.exists(jpg_path):
            print(f"[-] Missing comic slide image: vg{i}")
            success = False
    if success:
        print("[+] vg_intro/ vg1-vg5 images (.png & .jpg) present.")

    print("\n" + "="*50)
    if success:
        print("ALL PROLOGUE & MOTION-COMIC VERIFICATIONS PASSED (100% GREEN)!")
        sys.exit(0)
    else:
        print("SOME VERIFICATIONS FAILED!")
        sys.exit(1)

if __name__ == "__main__":
    main()
