"""
Generates 4 custom Sci-Fi audio cues for Project VANGUARD Opening Prologue:
1. prologue_click.wav: Crisp tactical terminal click / shutter (~150ms).
2. prologue_alarm.wav: Distant two-tone red-alert lockdown klaxon (~1200ms).
3. prologue_tick.wav: Subtle rhythmic digital countdown telemetry tick (~100ms).
4. prologue_impact.wav: Deep cinematic sub-bass impact / metallic slam (~1500ms).
"""

import math
import struct
import wave
import os
import shutil

SAMPLE_RATE = 44100

def write_wav(filename, samples):
    os.makedirs(os.path.dirname(filename), exist_ok=True)
    with wave.open(filename, 'wb') as wav:
        wav.setnchannels(1)       # Mono
        wav.setsampwidth(2)       # 16-bit
        wav.setframerate(SAMPLE_RATE)
        packed = bytearray()
        for s in samples:
            # Clamp to -1.0 .. 1.0
            clamped = max(-1.0, min(1.0, s))
            val = int(clamped * 32767.0)
            packed.extend(struct.pack('<h', val))
        wav.writeframes(packed)
    print(f"[OK] Generated {filename} ({len(samples)/SAMPLE_RATE:.2f}s)")

def make_click():
    # ~150 ms tactical terminal click
    duration = 0.15
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        # Envelope: very fast attack (2ms), exponential decay
        env = math.exp(-t * 35.0) if t >= 0.002 else (t / 0.002)
        # Dual frequency metallic blip + high click
        sig = 0.6 * math.sin(2.0 * math.pi * 2400.0 * t) + \
              0.4 * math.sin(2.0 * math.pi * 1200.0 * t)
        samples.append(sig * env * 0.7)
    return samples

def make_alarm():
    # ~1.2 s distant, muffled two-tone red-alert lockdown klaxon (2 pulses)
    duration = 1.25
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        # 2 pulses: pulse 1 at 0.0..0.45s, pulse 2 at 0.55..1.0s
        pulse_val = 0.0
        for p_start in [0.05, 0.55]:
            p_t = t - p_start
            if 0.0 <= p_t <= 0.42:
                # Envelope for each pulse
                p_env = math.sin(math.pi * (p_t / 0.42)) ** 0.8
                # Two-tone siren pitch bend 480 Hz -> 640 Hz
                freq = 480.0 + 160.0 * (p_t / 0.42)
                # Muffled tone (fundamental + slight second harmonic)
                s = 0.75 * math.sin(2.0 * math.pi * freq * p_t) + \
                    0.25 * math.sin(2.0 * math.pi * freq * 2.0 * p_t)
                pulse_val += s * p_env * 0.65
        samples.append(pulse_val)
    return samples

def make_tick():
    # ~100 ms crisp digital telemetry tick
    duration = 0.10
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 60.0)
        sig = 0.6 * math.sin(2.0 * math.pi * 3200.0 * t) + \
              0.4 * math.sin(2.0 * math.pi * 800.0 * t)
        samples.append(sig * env * 0.55)
    return samples

def make_impact():
    # ~1.5 s deep cinematic sub-bass impact / metallic slam
    duration = 1.50
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        # Envelope: instant attack, long sub-bass decay
        env_sub = math.exp(-t * 2.5)
        # Pitch starts around 75Hz and sweeps down to 45Hz
        freq = 45.0 + 30.0 * math.exp(-t * 6.0)
        sub = math.sin(2.0 * math.pi * freq * t)
        
        # High-mid metallic snap at initial impact (first 60ms)
        env_snap = math.exp(-t * 45.0)
        snap = 0.5 * math.sin(2.0 * math.pi * 320.0 * t) + \
               0.3 * math.sin(2.0 * math.pi * 180.0 * t)
        
        val = 0.8 * (sub * env_sub) + 0.4 * (snap * env_snap)
        samples.append(val * 0.85)
    return samples

def main():
    sounds = {
        'prologue_click.wav': make_click(),
        'prologue_alarm.wav': make_alarm(),
        'prologue_tick.wav': make_tick(),
        'prologue_impact.wav': make_impact()
    }
    
    target_dirs = [
        'assets/sounds',
        'build/Desktop_Qt_6_11_1_MinGW_64_bit_Debug/assets/sounds',
        'build/Desktop_Qt_6_11_1_MinGW_64_bit_Debug/FPSLabGame/assets/sounds'
    ]
    
    for name, data in sounds.items():
        for d in target_dirs:
            p = os.path.join(d, name)
            write_wav(p, data)

if __name__ == '__main__':
    main()
