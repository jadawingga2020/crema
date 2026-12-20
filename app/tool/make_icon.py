"""Generate Crema app icon + splash mark."""
from PIL import Image, ImageDraw, ImageFilter
import math, os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icon")
OUT = os.path.abspath(OUT)
S = 2048  # supersample canvas
SS = S / 1024.0


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def draw_mark(size, ring_r, ring_w, mode="full"):
    """Draw the crema mark on transparent canvas of `size`."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = size / 2.0
    scale = size / 1024.0

    ring_r *= scale
    ring_w *= scale
    box = [c - ring_r, c - ring_r, c + ring_r, c + ring_r]

    # glow behind ring
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.arc(box, 120, 60, fill=(233, 162, 74, 90), width=int(ring_w * 1.6))
    glow = glow.filter(ImageFilter.GaussianBlur(28 * scale))
    img.alpha_composite(glow)

    start, end = 120, 60
    steps = 120
    total = 300.0
    deep = (168, 95, 40)
    mid = (227, 155, 71)
    bright = (247, 205, 138)
    for i in range(steps):
        a0 = start + total * i / steps
        a1 = start + total * (i + 1) / steps + 0.35
        t = i / (steps - 1)
        if t < 0.55:
            col = lerp(deep, mid, t / 0.55)
        else:
            col = lerp(mid, bright, (t - 0.55) / 0.45)
        d.arc(box, a0, a1, fill=col + (255,), width=int(ring_w))

    # round caps
    for ang, col in ((start, deep), (end, bright)):
        rad = math.radians(ang)
        x = c + ring_r * math.cos(rad)
        y = c + ring_r * math.sin(rad)
        rr = ring_w / 2
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=col + (255,))

    # espresso droplet (smooth teardrop)
    drop_c = (c, c + 56 * scale)
    drop_r = 128 * scale
    tip_y = drop_c[1] - drop_r * 1.95

    def cubic(p0, p1, p2, p3, n=40):
        pts = []
        for i in range(n + 1):
            t = i / n
            mt = 1 - t
            x = (mt ** 3) * p0[0] + 3 * (mt ** 2) * t * p1[0] + 3 * mt * (t ** 2) * p2[0] + (t ** 3) * p3[0]
            y = (mt ** 3) * p0[1] + 3 * (mt ** 2) * t * p1[1] + 3 * mt * (t ** 2) * p2[1] + (t ** 3) * p3[1]
            pts.append((x, y))
        return pts

    left_t = (drop_c[0] - drop_r, drop_c[1])
    right_t = (drop_c[0] + drop_r, drop_c[1])
    tip = (drop_c[0], tip_y)
    left_side = cubic(left_t, (drop_c[0] - drop_r * 0.92, drop_c[1] - drop_r * 0.95), (drop_c[0] - drop_r * 0.34, tip_y + drop_r * 0.35), tip)
    right_side = cubic(tip, (drop_c[0] + drop_r * 0.34, tip_y + drop_r * 0.35), (drop_c[0] + drop_r * 0.92, drop_c[1] - drop_r * 0.95), right_t)
    body = left_side + right_side
    # bottom arc
    for i in range(0, 41):
        ang = math.radians(i * 180 / 40)
        body.append((drop_c[0] + drop_r * math.cos(ang), drop_c[1] + drop_r * math.sin(ang)))
    d.polygon(body, fill=(247, 240, 228, 255))
    # soft crema tint at bottom of droplet
    tint = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    td = ImageDraw.Draw(tint)
    td.ellipse(
        [drop_c[0] - drop_r * 0.86, drop_c[1] - drop_r * 0.1, drop_c[0] + drop_r * 0.86, drop_c[1] + drop_r * 0.95],
        fill=(216, 154, 92, 60),
    )
    tint = tint.filter(ImageFilter.GaussianBlur(16 * scale))
    img.alpha_composite(tint)
    d.polygon(body, outline=(255, 248, 236, 160), width=max(2, int(2.5 * scale)))
    return img


def background(size):
    img = Image.new("RGBA", (size, size), (8, 7, 6, 255))
    # vertical warm gradient
    top = (21, 14, 9)
    bottom = (7, 6, 5)
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / (size - 1)
        col = lerp(top, bottom, t)
        d.line([(0, y), (size, y)], fill=col + (255,))
    # radial amber glow
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    cx, cy = size * 0.5, size * 0.36
    rr = size * 0.55
    gd.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(214, 138, 66, 80))
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.12))
    img.alpha_composite(glow)
    return img


base = S
icon = background(base)
mark = draw_mark(base, ring_r=286, ring_w=62)
icon.alpha_composite(mark)
icon = icon.resize((1024, 1024), Image.LANCZOS)
icon.convert("RGB").save(os.path.join(OUT, "icon.png"), quality=95)

# adaptive foreground: transparent, mark smaller for safe zone
fg = draw_mark(base, ring_r=232, ring_w=52)
fg = fg.resize((1024, 1024), Image.LANCZOS)
fg.save(os.path.join(OUT, "icon_fg.png"))

# splash mark: transparent, larger breathing room
splash = draw_mark(1024, ring_r=250, ring_w=54)
splash.save(os.path.join(OUT, "splash.png"))

print("wrote icon.png, icon_fg.png, splash.png")
