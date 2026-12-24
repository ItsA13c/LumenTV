#!/usr/bin/env python3
"""Generate a crisp 1024x1024 Liquid Glass app icon for LumenTV."""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
OUT = Path(__file__).resolve().parent.parent / "LumenTV" / "App" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"


def make_icon() -> Image.Image:
    # Base dark obsidian-indigo vertical gradient
    img = Image.new("RGBA", (SIZE, SIZE), (10, 14, 28, 255))
    px = img.load()
    for y in range(SIZE):
        t = y / (SIZE - 1)
        for x in range(SIZE):
            u = x / (SIZE - 1)
            r = int(8 + 18 * (1 - t) + 12 * u)
            g = int(12 + 22 * (1 - t) + 8 * (1 - u))
            b = int(30 + 42 * (1 - t) + 28 * u)
            px[x, y] = (r, g, b, 255)

    # Soft luminous aura blobs (Liquid Glass refraction)
    blobs = [
        (290, 270, 420, (32, 206, 255, 130)),
        (730, 740, 430, (124, 92, 255, 125)),
        (720, 280, 280, (56, 224, 180, 70)),
    ]
    for cx, cy, rad, color in blobs:
        layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=color)
        layer = layer.filter(ImageFilter.GaussianBlur(135))
        img = Image.alpha_composite(img, layer)

    # Frosted Liquid Glass rounded-square lens frame
    card_margin = 165
    card_box = (card_margin, card_margin, SIZE - card_margin, SIZE - card_margin)
    card_radius = 190

    # Soft drop shadow under lens
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        (card_box[0], card_box[1] + 24, card_box[2], card_box[3] + 24),
        radius=card_radius,
        fill=(0, 0, 0, 115),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(42))
    img = Image.alpha_composite(img, shadow)

    # Translucent glass body
    glass = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glass)
    gd.rounded_rectangle(card_box, radius=card_radius, fill=(255, 255, 255, 28))

    # Top specular sheen inside glass card
    mask = Image.new("L", (SIZE, SIZE), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle(card_box, radius=card_radius, fill=255)

    sheen = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shd = ImageDraw.Draw(sheen)
    shd.ellipse((110, 40, 914, 520), fill=(255, 255, 255, 58))
    sheen = sheen.filter(ImageFilter.GaussianBlur(38))
    glass = Image.composite(Image.alpha_composite(glass, sheen), glass, mask)

    # Crisp glass rim highlight (top-left bright cyan/white, bottom-right violet)
    rim = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim)
    rd.rounded_rectangle(card_box, radius=card_radius, outline=(225, 248, 255, 165), width=6)
    img = Image.alpha_composite(img, glass)
    img = Image.alpha_composite(img, rim)

    # Central glowing prism play triangle
    cx, cy = SIZE // 2 + 18, SIZE // 2
    r_outer = 215
    pts = []
    for angle_deg in (0, 120, 240):
        rad = math.radians(angle_deg)
        pts.append((cx + r_outer * math.cos(rad), cy + r_outer * math.sin(rad)))

    # Glow behind play mark
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gld = ImageDraw.Draw(glow)
    gld.polygon(pts, fill=(60, 220, 255, 160))
    glow = glow.filter(ImageFilter.GaussianBlur(48))
    img = Image.alpha_composite(img, glow)

    # Crisp gradient-filled rounded triangle via mask
    tri_mask = Image.new("L", (SIZE, SIZE), 0)
    td = ImageDraw.Draw(tri_mask)
    td.polygon(pts, fill=255)
    # Softly round corners by blur + threshold
    tri_mask = tri_mask.filter(ImageFilter.GaussianBlur(14))
    tri_mask = tri_mask.point(lambda v: 255 if v > 120 else 0)
    tri_mask = tri_mask.filter(ImageFilter.GaussianBlur(1.5))

    tri_grad = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    tpx = tri_grad.load()
    for y in range(280, 750):
        ty = (y - 280) / 470.0
        for x in range(360, 760):
            tx = (x - 360) / 400.0
            r = int(235 - 110 * ty + 20 * tx)
            g = int(252 - 20 * ty - 30 * (1 - tx))
            b = int(255)
            tpx[x, y] = (max(0, min(255, r)), max(0, min(255, g)), b, 250)

    img = Image.composite(tri_grad, img, tri_mask)

    # Live pulse dot in upper-right corner of the glass frame
    dot_x, dot_y, dot_r = 738, 286, 28
    dot_glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    dgd = ImageDraw.Draw(dot_glow)
    dgd.ellipse((dot_x - 52, dot_y - 52, dot_x + 52, dot_y + 52), fill=(255, 72, 92, 165))
    dot_glow = dot_glow.filter(ImageFilter.GaussianBlur(24))
    img = Image.alpha_composite(img, dot_glow)

    dd = ImageDraw.Draw(img)
    dd.ellipse((dot_x - dot_r, dot_y - dot_r, dot_x + dot_r, dot_y + dot_r), fill=(255, 86, 102, 255))
    dd.ellipse((dot_x - 12, dot_y - 14, dot_x + 2, dot_y), fill=(255, 220, 225, 190))

    # Return RGB opaque PNG (Apple requires no alpha channel on App Store/app icons)
    return img.convert("RGB")


if __name__ == "__main__":
    OUT.parent.mkdir(parents=True, exist_ok=True)
    icon = make_icon()
    icon.save(OUT, "PNG")
    print(f"Wrote {OUT} ({icon.size})")
