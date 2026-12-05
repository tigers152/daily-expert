"""Renders the Know-It-All app icon: Atlas's face on a night chart.

Run: python3 KnowItAll/design/make_icon.py
Writes every PNG in Assets.xcassets/AppIcon.appiconset. Needs Pillow.
Proportions follow AtlasView.swift (body 0.78 x 0.86 of size, eyes at +-0.15).
"""
import math, os
from PIL import Image, ImageDraw, ImageFilter

S = 4            # supersampling factor
N = 1024 * S     # canvas size while drawing

NIGHT_TOP = (0x22, 0x2C, 0x40)
NIGHT_BOTTOM = (0x10, 0x15, 0x1E)
GRID = (0x28, 0x31, 0x47)
GOLD = (0xF2, 0xB4, 0x41)
GOLD_MID = (0xE3, 0xA4, 0x2C)
GOLD_DEEP = (0xA8, 0x73, 0x0C)
TEAL = (0x3C, 0xC7, 0xAE)
INK = (0x1E, 0x2A, 0x3B)
EYE = (0xFF, 0xFD, 0xF8)
CORAL = (0xF0, 0x7A, 0x6C)

def hexagon(cx, cy, r, squash=1.0):
    """Pointy-top hexagon. r is the circumradius; width = sqrt(3) * r."""
    return [(cx + r * math.cos(math.radians(60 * i - 90)),
             cy + r * squash * math.sin(math.radians(60 * i - 90))) for i in range(6)]

def vgradient(size, top, bottom):
    w, h = size
    g = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / max(1, h - 1)
        g.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return g.resize((w, h))

def background():
    img = vgradient((N, N), NIGHT_TOP, NIGHT_BOTTOM).convert("RGBA")
    d = ImageDraw.Draw(img)
    # Faint hex chart grid.
    r = 150 * S
    w = math.sqrt(3) * r
    row = 0
    y = -r
    while y < N + r:
        x0 = -w if row % 2 else -w / 2
        x = x0
        while x < N + w:
            d.polygon(hexagon(x, y, r), outline=GRID + (255,), width=7 * S)
            x += w
        y += 1.5 * r
        row += 1
    # Soft gold glow behind Atlas.
    glow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([N * 0.16, N * 0.2, N * 0.84, N * 0.9], fill=GOLD + (95,))
    glow = glow.filter(ImageFilter.GaussianBlur(110 * S))
    return Image.alpha_composite(img, glow)

def atlas(img):
    d = ImageDraw.Draw(img)
    size = 620 * S                      # Atlas "size" (body width / 0.78)
    cx = N / 2
    cy = N * 0.585                      # body center
    u = lambda v: cy + v * size         # vertical offset from body center
    x = lambda v: cx + v * size

    # Antenna stalk and compass needle.
    stalk_w = 0.05 * size
    d.rounded_rectangle([cx - stalk_w / 2, u(-0.56), cx + stalk_w / 2, u(-0.38)],
                        radius=stalk_w / 2, fill=GOLD_DEEP)
    ny = u(-0.62)
    nw, nh = 0.075 * size, 0.15 * size
    d.polygon([(cx, ny - nh), (cx + nw, ny), (cx - nw, ny)], fill=TEAL)
    d.polygon([(cx, ny + nh), (cx + nw, ny), (cx - nw, ny)], fill=EYE)
    pr = 0.03 * size
    d.ellipse([cx - pr, ny - pr, cx + pr, ny + pr], fill=GOLD_DEEP)

    # Ground shadow.
    sh = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([x(-0.3), u(0.43), x(0.3), u(0.5)], fill=(0, 0, 0, 120))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(14 * S)))
    d = ImageDraw.Draw(img)

    # Body: hex with outline, gradient fill, chart lines, gloss.
    body_w = 0.78 * size
    r = body_w / math.sqrt(3)
    squash = (0.86 * size / 2) / r
    outer = hexagon(cx, cy, r + 0.03 * size, squash)
    d.polygon(outer, fill=GOLD_DEEP)
    inner = hexagon(cx, cy, r - 0.01 * size, squash)
    fill = vgradient((N, N), GOLD, GOLD_MID).convert("RGBA")
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).polygon(inner, fill=255)
    img.paste(fill, (0, 0), mask)
    lines = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lines)
    top_y = cy - r * squash
    h = 2 * r * squash
    for f in (0.22, 0.8):
        yy = top_y + h * f
        pts = [(cx - body_w / 2 + body_w * t / 40,
                yy + 0.07 * h * 4 * (t / 40) * (1 - t / 40)) for t in range(41)]
        ld.line(pts, fill=GOLD_DEEP + (70,), width=int(0.014 * size))
    img.paste(Image.alpha_composite(img.copy(), lines), (0, 0), mask)
    d = ImageDraw.Draw(img)
    gloss = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    gw, gh = 0.24 * size, 0.08 * size
    gx, gy = cx - 0.16 * size, cy - 0.27 * size
    ImageDraw.Draw(gloss).ellipse([gx - gw / 2, gy - gh / 2, gx + gw / 2, gy + gh / 2], fill=(255, 255, 255, 90))
    gloss = gloss.rotate(24, center=(gx, gy), resample=Image.BICUBIC)
    img.alpha_composite(gloss)
    d = ImageDraw.Draw(img)

    # Brows.
    for side in (-1, 1):
        bx, by = x(0.15 * side), u(-0.215)
        bw, bh = 0.11 * size, 0.032 * size
        brow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        ImageDraw.Draw(brow).rounded_rectangle([bx - bw / 2, by - bh / 2, bx + bw / 2, by + bh / 2],
                                               radius=bh / 2, fill=INK + (230,))
        img.alpha_composite(brow.rotate(-8 * side, center=(bx, by), resample=Image.BICUBIC))
    d = ImageDraw.Draw(img)

    # Eyes: big, curious, looking slightly up and right.
    for side in (-1, 1):
        ex, ey = x(0.15 * side), u(-0.03)
        ew, eh = 0.2 * size, 0.24 * size
        d.ellipse([ex - ew / 2, ey - eh / 2, ex + ew / 2, ey + eh / 2], fill=EYE)
        px, py = ex + 0.02 * size, ey - 0.01 * size
        pr = ew * 0.31
        d.ellipse([px - pr, py - pr, px + pr, py + pr], fill=INK)
        sr = ew * 0.11
        sx, sy = px + ew * 0.12, py - eh * 0.12
        d.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=EYE)
        tr = ew * 0.05
        tx, ty = px - ew * 0.1, py + eh * 0.1
        d.ellipse([tx - tr, ty - tr, tx + tr, ty + tr], fill=EYE)

    # Cheeks.
    blush = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    bd = ImageDraw.Draw(blush)
    for side in (-1, 1):
        bx, by = x(0.27 * side), u(0.1)
        bd.ellipse([bx - 0.055 * size, by - 0.032 * size, bx + 0.055 * size, by + 0.032 * size], fill=CORAL + (130,))
    img.alpha_composite(blush.filter(ImageFilter.GaussianBlur(3 * S)))
    d = ImageDraw.Draw(img)

    # Open smile with a coral tongue.
    mw, mh = 0.22 * size, 0.12 * size
    mx, my = cx, u(0.15)
    d.chord([mx - mw / 2, my - mh, mx + mw / 2, my + mh], 0, 180, fill=INK)
    tw, th = 0.1 * size, 0.06 * size
    tongue = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(tongue).ellipse([mx - tw / 2, my + mh - th * 1.15, mx + tw / 2, my + mh + th * 0.4], fill=CORAL)
    mouth_mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mouth_mask).chord([mx - mw / 2, my - mh, mx + mw / 2, my + mh], 0, 180, fill=255)
    img.paste(tongue, (0, 0), Image.composite(tongue.getchannel("A"), Image.new("L", (N, N), 0), mouth_mask))
    return img

def render():
    img = background()
    img = atlas(img)
    return img.resize((1024, 1024), Image.LANCZOS).convert("RGB")

def render_dark():
    """iOS 18 dark icon: Atlas on a transparent background (the system supplies the dark plate)."""
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    glow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([N * 0.18, N * 0.22, N * 0.82, N * 0.88], fill=GOLD + (70,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(110 * S)))
    img = atlas(img)
    return img.resize((1024, 1024), Image.LANCZOS)

def render_tinted(dark):
    """iOS 18 tinted icon: a grayscale image the system colors with the user's tint."""
    gray = dark.convert("LA")
    # Lift the mid tones so the face stays readable once tinted.
    l, a = gray.split()
    l = l.point(lambda v: int(40 + v * 0.85))
    return Image.merge("LA", (l, a)).convert("RGBA")

def mac_icon(full):
    """macOS style: the square artwork in a rounded rect with margin and a soft shadow."""
    canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    inset, side = 100, 824
    art = full.resize((side, side), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, side - 1, side - 1], radius=185, fill=255)
    shadow = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([inset, inset + 12, inset + side, inset + side + 12], radius=185, fill=(0, 0, 0, 110))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(18)))
    canvas.paste(art, (inset, inset), mask)
    return canvas

if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "KnowItAll", "Assets.xcassets", "AppIcon.appiconset")
    full = render()
    full.save(os.path.join(out, "icon_1024.png"))
    dark = render_dark()
    dark.save(os.path.join(out, "icon_1024_dark.png"))
    render_tinted(dark).save(os.path.join(out, "icon_1024_tinted.png"))
    mac = mac_icon(full)
    for pts in (16, 32, 128, 256, 512):
        for scale in (1, 2):
            px = pts * scale
            mac.resize((px, px), Image.LANCZOS).save(os.path.join(out, f"mac_{pts}@{scale}x.png"))
    print("wrote icons to", os.path.normpath(out))
