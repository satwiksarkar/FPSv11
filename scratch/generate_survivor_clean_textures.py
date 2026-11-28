"""
Generates clean, separated textures for the 2039 Facility Survivor:
- survivor_face.png: High-fidelity natural human facial texture (APPLIED ONLY TO HEAD).
- survivor_jacket.png: Dark charcoal utility jacket & fabric texture (APPLIED TO TORSO & ARMS).
- survivor_pants.png: Dark grey cargo trousers with reinforced knee pads (APPLIED TO LEGS).
- survivor.png: Clean utility fabric texture (fallback).
"""
import os
import random
from PIL import Image, ImageDraw

def hex_to_rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def generate_textures():
    os.makedirs('assets/textures', exist_ok=True)
    random.seed(42)

    # =========================================================================
    # 1. SURVIVOR FACE (128x128) - STRICTLY FOR THE HEAD
    # =========================================================================
    w, h = 128, 128
    img_face = Image.new('RGBA', (w, h), (0, 0, 0, 255))
    draw = ImageDraw.Draw(img_face)

    c_skin = hex_to_rgb('#C89D7C')
    c_skin_shadow = hex_to_rgb('#A67858')
    c_skin_highlight = hex_to_rgb('#D6AF8E')
    c_hair = hex_to_rgb('#241E1A')
    c_eye_white = (235, 238, 240)
    c_iris = hex_to_rgb('#2A3845')
    c_pupil = hex_to_rgb('#111418')
    c_lips = hex_to_rgb('#9E6052')

    # Skin base
    draw.rectangle([0, 0, w, h], fill=(*c_skin, 255))

    # Add subtle skin texture variation
    for y in range(h):
        for x in range(w):
            if (x + y) % 2 == 0:
                noise = random.randint(-3, 3)
                r = max(0, min(255, c_skin[0] + noise))
                g = max(0, min(255, c_skin[1] + noise))
                b = max(0, min(255, c_skin[2] + noise))
                img_face.putpixel((x, y), (r, g, b, 255))

    # Short practical dark hair on top (y: 0..28) and sides (x: 0..16 and 112..127)
    draw.rectangle([0, 0, w, 24], fill=(*c_hair, 255))
    for x in range(0, w, 2):
        hair_len = random.randint(22, 32)
        draw.line([(x, 0), (x, hair_len)], fill=(*c_hair, 255), width=2)

    # Sideburns / Side Hair
    draw.rectangle([0, 20, 16, 68], fill=(*c_hair, 255))
    draw.rectangle([112, 20, 127, 68], fill=(*c_hair, 255))

    # Forehead shading under hair
    for y in range(26, 36):
        alpha = int(255 * (1.0 - (y - 26) / 10.0) * 0.4)
        draw.line([(18, y), (110, y)], fill=(*c_skin_shadow, alpha))

    # Eyebrows (y: 44..49)
    draw.rectangle([28, 44, 54, 49], fill=(*c_hair, 255))
    draw.rectangle([74, 44, 100, 49], fill=(*c_hair, 255))

    # Eyes (y: 52..62)
    # Left eye
    draw.rectangle([30, 53, 52, 61], fill=(*c_eye_white, 255))
    draw.rectangle([37, 53, 46, 61], fill=(*c_iris, 255))
    draw.rectangle([40, 55, 43, 59], fill=(*c_pupil, 255))
    draw.point((38, 55), fill=(255, 255, 255, 255)) # reflection catchlight
    draw.line([(28, 52), (54, 52)], fill=(*c_hair, 255), width=2) # upper eyelid

    # Right eye
    draw.rectangle([76, 53, 98, 61], fill=(*c_eye_white, 255))
    draw.rectangle([82, 53, 91, 61], fill=(*c_iris, 255))
    draw.rectangle([85, 55, 88, 59], fill=(*c_pupil, 255))
    draw.point((83, 55), fill=(255, 255, 255, 255)) # reflection catchlight
    draw.line([(74, 52), (100, 52)], fill=(*c_hair, 255), width=2) # upper eyelid

    # Nose Bridge & Nostril Shading (y: 62..82)
    draw.rectangle([61, 62, 67, 78], fill=(*c_skin_highlight, 255))
    draw.line([(59, 64), (59, 78)], fill=(*c_skin_shadow, 255), width=2) # left shadow
    draw.line([(69, 64), (69, 78)], fill=(*c_skin_shadow, 255), width=2) # right shadow
    draw.rectangle([56, 78, 72, 82], fill=(*c_skin_shadow, 255)) # nose tip & nostrils
    draw.rectangle([58, 80, 61, 82], fill=(*c_hair, 255)) # left nostril
    draw.rectangle([67, 80, 70, 82], fill=(*c_hair, 255)) # right nostril

    # Mouth & Lips (y: 90..98)
    draw.rectangle([50, 91, 78, 94], fill=(*c_lips, 255)) # upper lip
    draw.line([(48, 94), (80, 94)], fill=(110, 50, 40, 255), width=2) # mouth parting line
    draw.rectangle([52, 95, 76, 97], fill=(*c_lips, 255)) # lower lip

    # Chin & Jaw Shading (y: 104..127)
    draw.rectangle([48, 104, 80, 110], fill=(*c_skin_highlight, 255)) # chin highlight
    for y in range(112, 128):
        draw.line([(16, y), (112, y)], fill=(*c_skin_shadow, 255))

    img_face.save('assets/textures/survivor_face.png')
    print('[OK] assets/textures/survivor_face.png generated.')

    # =========================================================================
    # 2. SURVIVOR JACKET (128x128) - STRICTLY FOR UTILITY JACKET & ARMS
    # NO FACIAL FEATURES WHATSOEVER!
    # =========================================================================
    img_jacket = Image.new('RGBA', (w, h), (0, 0, 0, 255))
    draw_j = ImageDraw.Draw(img_jacket)

    c_jacket_base = hex_to_rgb('#30343B')
    c_jacket_dark = hex_to_rgb('#252930')
    c_jacket_pocket = hex_to_rgb('#3A4048')
    c_zipper = hex_to_rgb('#1E2228')
    c_zipper_teeth = hex_to_rgb('#8A94A0')
    c_strap = hex_to_rgb('#1A1C20')

    # Base fabric
    draw_j.rectangle([0, 0, w, h], fill=(*c_jacket_base, 255))

    # Tactical fabric weave
    for y in range(h):
        for x in range(w):
            if (x + y) % 3 == 0:
                n = random.randint(-4, 4)
                r = max(0, min(255, c_jacket_base[0] + n))
                g = max(0, min(255, c_jacket_base[1] + n))
                b = max(0, min(255, c_jacket_base[2] + n))
                img_jacket.putpixel((x, y), (r, g, b, 255))

    # Collar / Undershirt trim at top (y: 0..14)
    draw_j.rectangle([0, 0, w, 12], fill=(*c_jacket_dark, 255))
    draw_j.polygon([(52, 0), (76, 0), (64, 14)], fill=(18, 20, 24, 255))

    # Central Storm Flap & Heavy Zipper (x: 60..68, y: 14..127)
    draw_j.rectangle([60, 14, 68, 127], fill=(*c_zipper, 255))
    for y in range(16, 126, 4):
        draw_j.line([(63, y), (65, y)], fill=(*c_zipper_teeth, 255), width=2)

    # Left Chest Cargo Pocket (x: 16..48, y: 34..74)
    draw_j.rectangle([16, 34, 48, 74], fill=(*c_jacket_pocket, 255))
    draw_j.rectangle([14, 28, 50, 38], fill=(*c_strap, 255)) # Pocket flap
    draw_j.rectangle([16, 34, 48, 74], outline=(*c_jacket_dark, 255), width=2)
    draw_j.rectangle([30, 48, 34, 52], fill=(*c_zipper_teeth, 255)) # Snap button

    # Right Chest Cargo Pocket (x: 80..112, y: 34..74)
    draw_j.rectangle([80, 34, 112, 74], fill=(*c_jacket_pocket, 255))
    draw_j.rectangle([78, 28, 114, 38], fill=(*c_strap, 255)) # Pocket flap
    draw_j.rectangle([80, 34, 112, 74], outline=(*c_jacket_dark, 255), width=2)
    draw_j.rectangle([94, 48, 98, 52], fill=(*c_zipper_teeth, 255)) # Snap button

    # Reinforced Shoulder / Elbow Pad Seam lines
    draw_j.line([(10, 14), (10, 127)], fill=(*c_jacket_dark, 255), width=2)
    draw_j.line([(118, 14), (118, 127)], fill=(*c_jacket_dark, 255), width=2)
    draw_j.line([(0, 88), (127, 88)], fill=(*c_jacket_dark, 255), width=2) # Waist hem seam

    img_jacket.save('assets/textures/survivor_jacket.png')
    print('[OK] assets/textures/survivor_jacket.png generated.')

    # =========================================================================
    # 3. SURVIVOR PANTS (128x128) - STRICTLY FOR CARGO TROUSERS & LEGS
    # NO FACIAL FEATURES WHATSOEVER!
    # =========================================================================
    img_pants = Image.new('RGBA', (w, h), (0, 0, 0, 255))
    draw_p = ImageDraw.Draw(img_pants)

    c_pants_base = hex_to_rgb('#484E56')
    c_pants_dark = hex_to_rgb('#383D44')
    c_kneepad = hex_to_rgb('#24282F')
    c_stitch = hex_to_rgb('#2D323A')

    # Base fabric
    draw_p.rectangle([0, 0, w, h], fill=(*c_pants_base, 255))

    # Ripstop grid texture
    for y in range(h):
        for x in range(w):
            if (x % 8 == 0) or (y % 8 == 0):
                img_pants.putpixel((x, y), (*c_pants_dark, 255))
            elif (x + y) % 3 == 0:
                n = random.randint(-3, 3)
                r = max(0, min(255, c_pants_base[0] + n))
                g = max(0, min(255, c_pants_base[1] + n))
                b = max(0, min(255, c_pants_base[2] + n))
                img_pants.putpixel((x, y), (r, g, b, 255))

    # Center vertical trouser seam
    draw_p.line([(64, 0), (64, 127)], fill=(*c_stitch, 255), width=2)

    # Thigh Cargo Utility Pockets (y: 22..62)
    # Left pocket
    draw_p.rectangle([12, 22, 46, 62], fill=(*c_pants_dark, 255))
    draw_p.rectangle([10, 18, 48, 26], fill=(*c_kneepad, 255)) # Flap
    draw_p.rectangle([12, 22, 46, 62], outline=(*c_stitch, 255), width=2)
    # Right pocket
    draw_p.rectangle([82, 22, 116, 62], fill=(*c_pants_dark, 255))
    draw_p.rectangle([80, 18, 118, 26], fill=(*c_kneepad, 255)) # Flap
    draw_p.rectangle([82, 22, 116, 62], outline=(*c_stitch, 255), width=2)

    # Reinforced Tactical Knee Pad Area (y: 72..108)
    draw_p.rectangle([20, 72, 108, 108], fill=(*c_kneepad, 255))
    draw_p.rectangle([22, 74, 106, 106], outline=(*c_stitch, 255), width=2)
    # Horizontal flex pleats on knee pad
    draw_p.line([(24, 82), (104, 82)], fill=(*c_stitch, 255), width=2)
    draw_p.line([(24, 90), (104, 90)], fill=(*c_stitch, 255), width=2)
    draw_p.line([(24, 98), (104, 98)], fill=(*c_stitch, 255), width=2)

    # Bottom cuff seam (y: 118..127)
    draw_p.rectangle([0, 120, w, 127], fill=(*c_pants_dark, 255))

    img_pants.save('assets/textures/survivor_pants.png')
    print('[OK] assets/textures/survivor_pants.png generated.')

    # Also overwrite survivor.png with clean jacket texture so nothing ever sees faces
    img_jacket.save('assets/textures/survivor.png')
    print('[OK] assets/textures/survivor.png updated with clean utility jacket texture.')

if __name__ == '__main__':
    generate_textures()
