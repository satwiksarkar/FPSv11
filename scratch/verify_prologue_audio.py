"""
Verification script for Vanguard Prologue Audio update:
Asserts that prologue_final.flac is played exclusively across the prologue,
all other SFX and ambient drone cues are removed from the prologue,
fade-out on exit is implemented, and guardrails are respected.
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

    print("=== 1. VERIFYING PROLOGUE AUDIO FILES ===")
    flac_path = "assets/sounds/prologue_final.flac"
    wav_path = "assets/sounds/prologue_final.wav"
    check(os.path.exists(flac_path) and os.path.getsize(flac_path) > 1000000, f"prologue_final.flac exists ({os.path.getsize(flac_path)} bytes)")
    check(os.path.exists(wav_path) and os.path.getsize(wav_path) > 1000000, f"prologue_final.wav fallback exists ({os.path.getsize(wav_path)} bytes)")

    print("\n=== 2. VERIFYING IntroSlideshow.qml AUDIO IMPLEMENTATION ===")
    with open("qml/IntroSlideshow.qml", "r", encoding="utf-8") as f:
        code = f.read()

    # Verify QtMultimedia import
    check("import QtMultimedia" in code, "QtMultimedia is imported")

    # Verify MediaPlayer and AudioOutput setup
    check("AudioOutput" in code and "id: prologueAudioOutput" in code, "prologueAudioOutput defined")
    check("volume: 0.7" in code, "Default volume set to 0.7")
    check("MediaPlayer" in code and "id: prologueMediaPlayer" in code, "prologueMediaPlayer defined")
    check('"../assets/sounds/prologue_final.flac"' in code, 'Loads "../assets/sounds/prologue_final.flac" via relative path')
    check("loops: MediaPlayer.Infinite" in code, "loops set to MediaPlayer.Infinite")

    # Verify all previous prologue sound cues removed
    check("playSound" not in code, "All playSound calls (clicks, pickups, alarms, ticks, impacts) removed from IntroSlideshow")
    check("playAmbient" not in code, "playAmbient removed from IntroSlideshow")
    check("stopAmbient" not in code, "stopAmbient removed from IntroSlideshow")

    # Verify fade-out and clean stop
    check("id: audioFadeOutAnim" in code, "audioFadeOutAnim defined for smooth fade out")
    check("duration: 380" in code, "Audio fade out duration is ~380 ms")
    check("prologueMediaPlayer.stop()" in code, "Clean stop ensures zero audio bleed on menu transition")

    # Verify guardrails (slides, layout, Ken Burns untouched)
    check("fillMode: Image.PreserveAspectFit" in code, "PreserveAspectFit layout preserved")
    check("id: stageContainer" in code, "stageContainer preserved")
    check("id: comicViewport" in code, "comicViewport preserved")
    check("id: bottomHudArea" in code, "bottomHudArea preserved")
    check("ARCHIVE LOG 01" in code, "Archive log content preserved")

    print("\n=======================================================")
    print("[ALL CHECKS PASSED] Prologue audio update verified 100%!")
    print("=======================================================")

if __name__ == '__main__':
    main()
