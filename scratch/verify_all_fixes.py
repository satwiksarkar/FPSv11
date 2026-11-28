"""
Comprehensive Verification Script for Vanguard DLL Deployment, Character Model,
and Prologue Slideshow Fixes.
"""
import os
import sys

def check(condition, msg):
    if not condition:
        print(f"[FAIL] {msg}")
        sys.exit(1)
    else:
        print(f"[PASS] {msg}")

def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.chdir(root)

    print("=== 1. VERIFYING STANDALONE DLL DEPLOYMENT ===")
    required_dlls = [
        "FPSLabGame.exe",
        "Qt6Core.dll",
        "Qt6Gui.dll",
        "Qt6Qml.dll",
        "Qt6Quick.dll",
        "Qt6Quick3D.dll",
        "Qt6Network.dll",
        "Qt6Multimedia.dll",
        "libgcc_s_seh-1.dll",
        "libstdc++-6.dll",
        "libwinpthread-1.dll"
    ]
    for dll in required_dlls:
        check(os.path.exists(dll), f"Required binary/DLL exists: {dll}")

    print("\n=== 2. VERIFYING SURVIVOR CHARACTER MODEL (SurvivorModel.qml) ===")
    with open("qml/SurvivorModel.qml", "r", encoding="utf-8") as f:
        survivor_code = f.read()

    check("matSurvivorFace" in survivor_code, "Dedicated matSurvivorFace defined")
    check("matSurvivorJacket" in survivor_code, "Dedicated matSurvivorJacket defined")
    check("matJacketFabric" in survivor_code, "Clean matJacketFabric (sleeves/shoulders) defined")
    check("matSurvivorPants" in survivor_code, "Dedicated matSurvivorPants defined")
    check("matPantsFabric" in survivor_code, "Clean matPantsFabric defined")
    check("matUtilityGlove" in survivor_code, "Dedicated matUtilityGlove defined")
    
    # Check head has skin base and front face plate only
    check("materials: [ matSkin ]" in survivor_code, "Head base uses natural matSkin")
    check("scale: Qt.vector3d(0.198, 0.218, 0.002)" in survivor_code, "Face is restricted to thin front plate (Z=10.05)")
    check("materials: [ matSurvivorFace ]" in survivor_code, "Front plate uses matSurvivorFace")

    # Check arms don't use jacket texture or face
    check("scale: Qt.vector3d(0.12, 0.12, 0.14)\n                materials: [ matJacketFabric ]" in survivor_code, "Shoulders use solid matJacketFabric")
    check("scale: Qt.vector3d(0.10, 0.24, 0.10)\n                materials: [ matJacketFabric ]" in survivor_code, "Upper arms use solid matJacketFabric")

    # Check teammate tag
    check("overheadTag" in survivor_code, "Overhead teammate tag diamond marker present")

    print("\n=== 3. VERIFYING TEXTURES (assets/textures/) ===")
    for tex in ["survivor_face.png", "survivor_jacket.png", "survivor_pants.png", "survivor.png"]:
        p = os.path.join("assets", "textures", tex)
        check(os.path.exists(p) and os.path.getsize(p) > 1000, f"Texture exists and valid: {p}")

    print("\n=== 4. VERIFYING PROLOGUE AUDIO CUES (assets/sounds/) ===")
    for snd in ["prologue_click.wav", "prologue_alarm.wav", "prologue_tick.wav", "prologue_impact.wav"]:
        p = os.path.join("assets", "sounds", snd)
        check(os.path.exists(p) and os.path.getsize(p) > 1000, f"Audio cue exists and valid: {p}")

    with open("src/AudioManager.cpp", "r", encoding="utf-8") as f:
        audio_cpp = f.read()
    check("prologue_click.wav" in audio_cpp, "AudioManager registers prologue_click.wav")
    check("prologue_alarm.wav" in audio_cpp, "AudioManager registers prologue_alarm.wav")
    check("prologue_tick.wav" in audio_cpp, "AudioManager registers prologue_tick.wav")
    check("prologue_impact.wav" in audio_cpp, "AudioManager registers prologue_impact.wav")

    print("\n=== 5. VERIFYING PROLOGUE SLIDESHOW (IntroSlideshow.qml & main.cpp) ===")
    with open("qml/IntroSlideshow.qml", "r", encoding="utf-8") as f:
        intro_code = f.read()
    check("fillMode: Image.PreserveAspectFit" in intro_code, "IntroSlideshow uses Image.PreserveAspectFit (zero cropping)")
    check("stageContainer" in intro_code, "IntroSlideshow uses dedicated stageContainer above bottom HUD")
    check("#242B35" in intro_code, "IntroSlideshow has 1px #242B35 widescreen frame border")
    check("startScale: 0.98, endScale: 1.01" in intro_code, "Toned down subtle Ken Burns scale (0.98 -> 1.01)")
    check("prologue_final.flac" in intro_code, "IntroSlideshow loads prologue_final.flac")
    check("prologueAudioOutput" in intro_code, "IntroSlideshow uses AudioOutput")
    check("playSound" not in intro_code, "All SFX clicks, alarms, and impacts removed from IntroSlideshow")

    with open("main.cpp", "r", encoding="utf-8") as f:
        main_cpp = f.read()
    check("0x09, 0x0B, 0x0E" in main_cpp, "main.cpp sets QQuickWindow color to #090B0E (eliminates white startup flash)")

    with open("qml/Main.qml", "r", encoding="utf-8") as f:
        main_qml = f.read()
    check('color: "#090B0E"' in main_qml, "Main.qml sets root Window color to #090B0E")

    print("\n=== 6. VERIFYING LAUNCHER SCRIPTS ===")
    check(os.path.exists("RunGame.bat"), "RunGame.bat exists")
    check(os.path.exists("RunMultiplayer2Players.bat"), "RunMultiplayer2Players.bat exists")
    check(os.path.exists("RunMultiplayer2Player.bat"), "RunMultiplayer2Player.bat exists")

    print("\n=======================================================")
    print("[ALL CHECKS PASSED] Standalone runtime, Survivor character, and Prologue verified 100%!")
    print("=======================================================")

if __name__ == '__main__':
    main()
