"""
Generates the 2039 Facility Survivor Character Texture (survivor.png) for Project VANGUARD.
"""
from PIL import Image, ImageDraw
import os
import random

def hex_to_rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def generate_survivor_texture():
    random.seed(101)
    width, height = 256, 256
    img = Image.new('RGBA', (width, height), (0, 0, 0, 255))
    draw = ImageDraw.Draw(img)

    # 1. Background fill: Dark industrial charcoal #30343B
    c_charcoal = hex_to_rgb('#30343B')
    c_dark_grey = hex_to_rgb('#484E56')
    c_accent_strap = hex_to_rgb('#20242A')
    c_skin = hex_to_rgb('#C89D7C')
    c_skin_shadow = hex_to_rgb('#A67858')
    c_hair = hex_to_rgb('#2A221E')
    c_goggles = hex_to_rgb('#3C5064')
    c_badge_white = hex_to_rgb('#E2E6EA')
    c_boot_sole = hex_to_rgb('#1A1C20')
    c_steel_toe = hex_to_rgb('#404650')
    c_glove = hex_to_rgb('#282C32')

    # Fill base
    draw.rectangle([0, 0, width, height], fill=(*c_charcoal, 255))

    # --- QUADRANT 1: HEAD, FACE & GOGGLES (0..127, 0..127) ---
    # Face skin base
    draw.rectangle([10, 10, 118, 118], fill=(*c_skin, 255))
    # Subtle skin shading & jawline
    for y in range(80, 118):
        for x in range(10, 118):
            if (x - 64)**2 + (y - 70)**2 > 45**2 or y > 105:
                img.putpixel((x, y), (*c_skin_shadow, 255))

    # Eyes & Eyebrows
    draw.rectangle([34, 62, 48, 66], fill=(*c_hair, 255)) # Left eyebrow
    draw.rectangle([80, 62, 94, 66], fill=(*c_hair, 255)) # Right eyebrow
    draw.rectangle([36, 70, 46, 76], fill=(240, 240, 240, 255)) # Left eye white
    draw.rectangle([40, 71, 44, 75], fill=(40, 50, 60, 255))    # Left pupil
    draw.rectangle([82, 70, 92, 76], fill=(240, 240, 240, 255)) # Right eye white
    draw.rectangle([84, 71, 88, 75], fill=(40, 50, 60, 255))    # Right pupil

    # Nose & Mouth
    draw.rectangle([62, 75, 66, 88], fill=(*c_skin_shadow, 255)) # Nose bridge
    draw.rectangle([54, 98, 74, 102], fill=(160, 110, 95, 255))   # Mouth

    # Hair (Top & sides)
    draw.rectangle([10, 10, 118, 38], fill=(*c_hair, 255))
    for x in range(10, 118, 4):
        h_len = random.randint(25, 42)
        draw.line([(x, 10), (x, h_len)], fill=(*c_hair, 255), width=3)

    # Protective Goggles resting on forehead (y=38..54)
    draw.rectangle([10, 42, 118, 48], fill=(*c_accent_strap, 255)) # Goggle strap
    draw.rectangle([30, 36, 56, 54], fill=(*c_accent_strap, 255))  # Left goggle frame
    draw.rectangle([33, 39, 53, 51], fill=(*c_goggles, 255))       # Left lens
    draw.rectangle([72, 36, 98, 54], fill=(*c_accent_strap, 255))  # Right goggle frame
    draw.rectangle([75, 39, 95, 51], fill=(*c_goggles, 255))       # Right lens
    # Glass reflection glint
    draw.line([(35, 41), (43, 49)], fill=(180, 210, 230, 255), width=2)
    draw.line([(77, 41), (85, 49)], fill=(180, 210, 230, 255), width=2)

    # --- QUADRANT 2: UTILITY JACKET & EMPLOYEE BADGE (128..255, 0..127) ---
    draw.rectangle([128, 0, 255, 127], fill=(*c_charcoal, 255))
    # Fabric texture noise
    for y in range(0, 128):
        for x in range(128, 256):
            if (x + y) % 3 == 0:
                noise = random.randint(-4, 4)
                r = max(0, min(255, c_charcoal[0] + noise))
                g = max(0, min(255, c_charcoal[1] + noise))
                b = max(0, min(255, c_charcoal[2] + noise))
                img.putpixel((x, y), (r, g, b, 255))

    # Center heavy zipper & storm flap
    draw.rectangle([188, 12, 196, 127], fill=(*c_accent_strap, 255))
    for y in range(16, 127, 4):
        draw.line([(191, y), (193, y)], fill=(120, 130, 140, 255), width=2) # zipper teeth

    # Undershirt at collar
    draw.polygon([(182, 0), (202, 0), (192, 16)], fill=(20, 22, 26, 255))

    # Left & Right Chest Utility Pockets
    draw.rectangle([140, 35, 175, 75], fill=(*c_dark_grey, 255))
    draw.rectangle([138, 30, 177, 40], fill=(*c_accent_strap, 255)) # Pocket flap
    draw.rectangle([209, 35, 244, 75], fill=(*c_dark_grey, 255))
    draw.rectangle([207, 30, 246, 40], fill=(*c_accent_strap, 255)) # Pocket flap

    # Employee Identification Badge on right chest (x=214..238, y=48..70)
    draw.rectangle([214, 46, 238, 70], fill=(*c_badge_white, 255))
    draw.rectangle([216, 48, 224, 58], fill=(50, 60, 75, 255))   # Mini employee photo
    draw.line([(227, 50), (236, 50)], fill=(30, 35, 40, 255), width=1) # Name line
    draw.line([(227, 54), (236, 54)], fill=(30, 35, 40, 255), width=1) # Dept line
    # Barcode
    for bx in range(216, 236, 2):
        draw.line([(bx, 62), (bx, 67)], fill=(0, 0, 0, 255), width=1)
    # Lanyard clip / badge holder
    draw.rectangle([223, 42, 229, 46], fill=(160, 170, 180, 255))

    # Shoulder and Elbow Reinforced Padding
    draw.rectangle([132, 85, 175, 122], fill=(*c_dark_grey, 255))
    draw.rectangle([132, 85, 175, 122], outline=(*c_accent_strap, 255), width=2)
    draw.rectangle([209, 85, 252, 122], fill=(*c_dark_grey, 255))
    draw.rectangle([209, 85, 252, 122], outline=(*c_accent_strap, 255), width=2)

    # --- QUADRANT 3: CARGO TROUSERS & KNEE PADS (0..127, 128..255) ---
    draw.rectangle([0, 128, 127, 255], fill=(*c_dark_grey, 255))
    for y in range(128, 256):
        for x in range(0, 128):
            if (x * 2 + y) % 4 == 0:
                noise = random.randint(-3, 3)
                r = max(0, min(255, c_dark_grey[0] + noise))
                g = max(0, min(255, c_dark_grey[1] + noise))
                b = max(0, min(255, c_dark_grey[2] + noise))
                img.putpixel((x, y), (r, g, b, 255))

    # Cargo pockets
    draw.rectangle([12, 140, 52, 195], fill=(*c_charcoal, 255))
    draw.rectangle([10, 136, 54, 146], fill=(*c_accent_strap, 255)) # flap
    draw.rectangle([74, 140, 114, 195], fill=(*c_charcoal, 255))
    draw.rectangle([72, 136, 116, 146], fill=(*c_accent_strap, 255)) # flap

    # Reinforced Knee Pads (x=16..48, y=205..245 and 78..110)
    c_kneepad = hex_to_rgb('#32363E')
    draw.rectangle([14, 205, 50, 245], fill=(*c_kneepad, 255), outline=(*c_accent_strap, 255), width=2)
    draw.rectangle([76, 205, 112, 245], fill=(*c_kneepad, 255), outline=(*c_accent_strap, 255), width=2)
    # Rivets on knee pads
    for kx, ky in [(18, 209), (46, 209), (18, 241), (46, 241),
                   (80, 209), (108, 209), (80, 241), (108, 241)]:
        draw.rectangle([kx, ky, kx+2, ky+2], fill=(130, 140, 150, 255))

    # --- QUADRANT 4: SAFETY BOOTS, UTILITY BACKPACK, GLOVES (128..255, 128..255) ---
    draw.rectangle([128, 128, 255, 255], fill=(*c_boot_sole, 255))

    # Heavy-duty safety boot treads & steel toe
    draw.rectangle([132, 132, 185, 190], fill=(*c_steel_toe, 255)) # boot upper
    draw.rectangle([132, 182, 185, 194], fill=(*c_boot_sole, 255)) # heavy sole
    for tx in range(134, 184, 6):
        draw.rectangle([tx, 188, tx+4, 194], fill=(10, 12, 15, 255)) # tread lugs
    # Steel toe cap
    draw.arc([136, 134, 180, 160], 180, 360, fill=(160, 170, 185, 255), width=3)

    # Compact utility backpack (x=192..250, y=132..195)
    draw.rectangle([192, 132, 250, 195], fill=(*c_charcoal, 255), outline=(*c_accent_strap, 255), width=2)
    draw.rectangle([198, 140, 244, 165], fill=(*c_dark_grey, 255)) # top compartment
    draw.rectangle([198, 170, 244, 190], fill=(*c_dark_grey, 255)) # bottom compartment
    # Fastening straps
    draw.line([(206, 132), (206, 195)], fill=(*c_accent_strap, 255), width=3)
    draw.line([(236, 132), (236, 195)], fill=(*c_accent_strap, 255), width=3)

    # Dark utility gloves (x=132..185, y=200..250)
    draw.rectangle([132, 200, 185, 250], fill=(*c_glove, 255))
    # Knuckle padding ribs
    for py in range(212, 240, 6):
        draw.line([(138, py), (178, py)], fill=(*c_accent_strap, 255), width=2)

    # Wrist-mounted digital access band (x=192..250, y=205..245)
    draw.rectangle([192, 205, 250, 245], fill=(*c_accent_strap, 255))
    # Access band digital screen (cool status glow)
    draw.rectangle([206, 212, 236, 238], fill=(20, 30, 45, 255), outline=(60, 80, 105, 255), width=1)
    draw.line([(210, 218), (226, 218)], fill=(0, 200, 255, 255), width=2) # Status bar
    draw.line([(210, 224), (232, 224)], fill=(120, 180, 220, 255), width=1)
    draw.line([(210, 228), (228, 228)], fill=(120, 180, 220, 255), width=1)

    return img

if __name__ == '__main__':
    out_dir = os.path.join(os.path.dirname(__file__), '..', 'assets', 'textures')
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, 'survivor.png')
    img = generate_survivor_texture()
    img.save(out_path)
    print(f"Generated survivor texture: {out_path} ({img.size})")
