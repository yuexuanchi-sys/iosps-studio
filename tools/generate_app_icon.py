#!/usr/bin/env python3
"""Deterministic generator for the original macOS app icon of 拾光簿 (IOSPS).

Synthesizes a 2048x2048 supersampled warm-paper keepsake album icon with a
golden light aperture and sparkling candle-starlight motif using pure math +
Pillow (zero external assets, 100% original CC0-1.0 / MIT).
"""

from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

REPO_ROOT = Path(__file__).resolve().parent.parent
APPICON_DIR = REPO_ROOT / "app" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"
ASSETS_DIR = REPO_ROOT / "app" / "Resources" / "Assets.xcassets"

SLOTS = [
    ("16x16", "1x", 16, "icon_16x16.png"),
    ("16x16", "2x", 32, "icon_16x16@2x.png"),
    ("32x32", "1x", 32, "icon_32x32.png"),
    ("32x32", "2x", 64, "icon_32x32@2x.png"),
    ("128x128", "1x", 128, "icon_128x128.png"),
    ("128x128", "2x", 256, "icon_128x128@2x.png"),
    ("256x256", "1x", 256, "icon_256x256.png"),
    ("256x256", "2x", 512, "icon_256x256@2x.png"),
    ("512x512", "1x", 512, "icon_512x512.png"),
    ("512x512", "2x", 1024, "icon_512x512@2x.png"),
]


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_rgb(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(lerp(c1[0], c2[0], t))),
        int(round(lerp(c1[1], c2[1], t))),
        int(round(lerp(c1[2], c2[2], t))),
    )


def squircle_mask(size: int, inset: float, radius: float) -> Image.Image:
    """Create a smooth macOS continuous rounded rectangle mask."""
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    x0, y0 = inset, inset
    x1, y1 = size - inset, size - inset
    draw.rounded_rectangle([x0, y0, x1, y1], radius=radius, fill=255)
    return mask


def linear_gradient(
    size: tuple[int, int],
    top_left: tuple[int, int, int],
    bottom_right: tuple[int, int, int],
    angle_deg: float = 40.0,
) -> Image.Image:
    w, h = size
    rad = math.radians(angle_deg)
    dx, dy = math.cos(rad), math.sin(rad)
    # Build compact 256x256 gradient then resize smoothly for fast deterministic output.
    gw, gh = 256, 256
    img = Image.new("RGBA", (gw, gh))
    px = img.load()
    denom = abs(dx) + abs(dy)
    for y in range(gh):
        ny = y / (gh - 1) - 0.5
        for x in range(gw):
            nx = x / (gw - 1) - 0.5
            t = (nx * dx + ny * dy) / denom + 0.5
            r, g, b = lerp_rgb(top_left, bottom_right, t)
            px[x, y] = (r, g, b, 255)
    return img.resize((w, h), Image.Resampling.BICUBIC)


def draw_four_point_star(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    outer_r: float,
    inner_r: float,
    color: tuple[int, int, int, int],
) -> None:
    pts: list[tuple[float, float]] = []
    for i in range(8):
        angle = i * math.pi / 4.0 - math.pi / 2.0
        r = outer_r if i % 2 == 0 else inner_r
        pts.append((cx + math.cos(angle) * r, cy + math.sin(angle) * r))
    draw.polygon(pts, fill=color)


def render_master(size: int = 2048) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    # macOS HIG icon body sits inside ~10% margin with ~22.37% corner radius of body width.
    margin = size * 0.09765625  # 100px at 1024
    body_size = size - 2.0 * margin
    corner_r = body_size * 0.2237

    # 1. Soft grounded drop shadow for the rounded tile
    shadow_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow_layer)
    sdraw.rounded_rectangle(
        [margin, margin + size * 0.014, size - margin, size - margin + size * 0.014],
        radius=corner_r,
        fill=(58, 28, 20, 74),
    )
    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(radius=size * 0.022))
    canvas.alpha_composite(shadow_layer)

    # 2. Warm sunlit terracotta-apricot backdrop inside the macOS squircle
    tile = linear_gradient((size, size), (252, 237, 214), (218, 134, 108), angle_deg=48.0)

    # Soft warm golden halo in top-right quadrant
    halo = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    hdraw = ImageDraw.Draw(halo)
    hdraw.ellipse(
        [size * 0.30, size * 0.04, size * 1.05, size * 0.79],
        fill=(255, 244, 214, 155),
    )
    halo = halo.filter(ImageFilter.GaussianBlur(radius=size * 0.09))
    tile.alpha_composite(halo)

    # Subtle rose-terracotta vignette on lower-left
    vig = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    vdraw = ImageDraw.Draw(vig)
    vdraw.ellipse(
        [-size * 0.15, size * 0.45, size * 0.68, size * 1.15],
        fill=(146, 56, 48, 92),
    )
    vig = vig.filter(ImageFilter.GaussianBlur(radius=size * 0.11))
    tile.alpha_composite(vig)

    # Clip backdrop to macOS squircle
    mask = squircle_mask(size, margin, corner_r)
    tile_clipped = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    tile_clipped.paste(tile, (0, 0), mask)
    canvas.alpha_composite(tile_clipped)

    # Subtle glossy inner rim on squircle
    rim = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    rdraw = ImageDraw.Draw(rim)
    rdraw.rounded_rectangle(
        [margin + 3, margin + 3, size - margin - 3, size - margin - 3],
        radius=corner_r - 3,
        outline=(255, 249, 238, 125),
        width=max(3, size // 320),
    )
    canvas.alpha_composite(rim)

    # 3. Keepsake album ("拾光簿") centered cleanly inside tile
    book_x0 = size * 0.225
    book_y0 = size * 0.205
    book_x1 = size * 0.785
    book_y1 = size * 0.805
    book_r = size * 0.052

    # Book ambient shadow
    bshadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bsdraw = ImageDraw.Draw(bshadow)
    bsdraw.rounded_rectangle(
        [book_x0 + size * 0.012, book_y0 + size * 0.026, book_x1 + size * 0.012, book_y1 + size * 0.026],
        radius=book_r,
        fill=(72, 29, 22, 115),
    )
    bshadow = bshadow.filter(ImageFilter.GaussianBlur(radius=size * 0.026))
    canvas.alpha_composite(bshadow)

    # Subtle stacked warm paper pages peeking along right & bottom edge
    pages_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pdraw = ImageDraw.Draw(pages_layer)
    pdraw.rounded_rectangle(
        [book_x0 + size * 0.024, book_y0 + size * 0.016, book_x1 + size * 0.022, book_y1 + size * 0.014],
        radius=book_r,
        fill=(246, 234, 214, 255),
        outline=(212, 188, 160, 255),
        width=max(2, size // 512),
    )
    canvas.alpha_composite(pages_layer)

    # Warm cream linen book cover
    cover = linear_gradient((size, size), (255, 250, 240), (245, 229, 206), angle_deg=55.0)
    cover_mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(cover_mask).rounded_rectangle([book_x0, book_y0, book_x1, book_y1], radius=book_r, fill=255)
    cover_clipped = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    cover_clipped.paste(cover, (0, 0), cover_mask)
    canvas.alpha_composite(cover_clipped)

    # Terracotta leather spine on left side of album
    spine_w = size * 0.095
    spine = linear_gradient((size, size), (176, 76, 62), (124, 44, 38), angle_deg=85.0)
    spine_mask = Image.new("L", (size, size), 0)
    s_draw = ImageDraw.Draw(spine_mask)
    s_draw.rounded_rectangle([book_x0, book_y0, book_x0 + spine_w + book_r, book_y1], radius=book_r, fill=255)
    s_draw.rectangle([book_x0 + spine_w, book_y0, book_x0 + spine_w + book_r + 10, book_y1], fill=0)
    spine_clipped = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    spine_clipped.paste(spine, (0, 0), spine_mask)
    canvas.alpha_composite(spine_clipped)

    # Spine crease highlight & warm gold ribbon bookmark
    detail = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ddraw = ImageDraw.Draw(detail)
    crease_x = book_x0 + spine_w
    ddraw.line([(crease_x, book_y0 + size * 0.015), (crease_x, book_y1 - size * 0.015)], fill=(96, 34, 28, 150), width=max(3, size // 340))
    ddraw.line([(crease_x + size * 0.004, book_y0 + size * 0.015), (crease_x + size * 0.004, book_y1 - size * 0.015)], fill=(255, 245, 232, 190), width=max(2, size // 512))

    # Ribbon bookmark peeking from bottom of album
    rib_x0 = size * 0.625
    rib_x1 = size * 0.690
    rib_y0 = book_y1 - size * 0.012
    rib_y1 = book_y1 + size * 0.078
    ddraw.polygon(
        [
            (rib_x0, rib_y0),
            (rib_x1, rib_y0),
            (rib_x1, rib_y1),
            ((rib_x0 + rib_x1) / 2.0, rib_y1 - size * 0.025),
            (rib_x0, rib_y1),
        ],
        fill=(224, 158, 66, 255),
    )

    # Delicate gold album cover border
    ddraw.rounded_rectangle(
        [book_x0 + 2, book_y0 + 2, book_x1 - 2, book_y1 - 2],
        radius=book_r - 2,
        outline=(210, 174, 134, 180),
        width=max(3, size // 380),
    )
    canvas.alpha_composite(detail)

    # 4. Framed keepsake photo aperture inside the album cover
    frame_x0 = book_x0 + spine_w + size * 0.058
    frame_y0 = book_y0 + size * 0.075
    frame_x1 = book_x1 - size * 0.062
    frame_y1 = book_y0 + size * 0.425
    frame_r = size * 0.028

    # Photo aperture sunset-amber sky & warm horizon ("拾光")
    photo = linear_gradient((size, size), (255, 224, 162), (186, 86, 74), angle_deg=72.0)
    p_glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pg = ImageDraw.Draw(p_glow)
    sun_cx = (frame_x0 + frame_x1) * 0.52
    sun_cy = frame_y0 + (frame_y1 - frame_y0) * 0.46
    sun_r = size * 0.095
    pg.ellipse([sun_cx - sun_r * 1.9, sun_cy - sun_r * 1.9, sun_cx + sun_r * 1.9, sun_cy + sun_r * 1.9], fill=(255, 248, 222, 210))
    p_glow = p_glow.filter(ImageFilter.GaussianBlur(radius=size * 0.036))
    photo.alpha_composite(p_glow)

    pdraw2 = ImageDraw.Draw(photo)
    # Glowing golden sun disc
    pdraw2.ellipse([sun_cx - sun_r, sun_cy - sun_r, sun_cx + sun_r, sun_cy + sun_r], fill=(255, 247, 218, 255))
    # Layered soft warm twilight hills at bottom of keepsake photo
    pdraw2.polygon(
        [
            (frame_x0 - 10, frame_y1 + 10),
            (frame_x0 + (frame_x1 - frame_x0) * 0.30, frame_y0 + (frame_y1 - frame_y0) * 0.62),
            (frame_x0 + (frame_x1 - frame_x0) * 0.62, frame_y0 + (frame_y1 - frame_y0) * 0.78),
            (frame_x1 + 10, frame_y0 + (frame_y1 - frame_y0) * 0.58),
            (frame_x1 + 10, frame_y1 + 10),
        ],
        fill=(132, 58, 54, 235),
    )
    pdraw2.polygon(
        [
            (frame_x0 - 10, frame_y1 + 10),
            (frame_x0 + (frame_x1 - frame_x0) * 0.50, frame_y0 + (frame_y1 - frame_y0) * 0.76),
            (frame_x0 + (frame_x1 - frame_x0) * 0.80, frame_y0 + (frame_y1 - frame_y0) * 0.68),
            (frame_x1 + 10, frame_y1 + 10),
        ],
        fill=(94, 41, 42, 245),
    )

    # Sparkles inside and beside the light frame
    draw_four_point_star(pdraw2, frame_x0 + (frame_x1 - frame_x0) * 0.22, frame_y0 + (frame_y1 - frame_y0) * 0.25, size * 0.026, size * 0.007, (255, 250, 235, 245))
    draw_four_point_star(pdraw2, frame_x0 + (frame_x1 - frame_x0) * 0.81, frame_y0 + (frame_y1 - frame_y0) * 0.22, size * 0.018, size * 0.005, (255, 246, 220, 230))

    photo_mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(photo_mask).rounded_rectangle([frame_x0, frame_y0, frame_x1, frame_y1], radius=frame_r, fill=255)
    photo_clipped = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    photo_clipped.paste(photo, (0, 0), photo_mask)
    canvas.alpha_composite(photo_clipped)

    # Inner recessed frame stroke & two warm embossed caption bars below photo
    ornament = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(ornament)
    odraw.rounded_rectangle(
        [frame_x0, frame_y0, frame_x1, frame_y1],
        radius=frame_r,
        outline=(184, 128, 92, 165),
        width=max(3, size // 420),
    )
    bar_y = frame_y1 + size * 0.052
    bar_cx = (frame_x0 + frame_x1) / 2.0
    odraw.rounded_rectangle(
        [bar_cx - size * 0.092, bar_y, bar_cx + size * 0.092, bar_y + size * 0.017],
        radius=size * 0.0085,
        fill=(165, 76, 66, 210),
    )
    bar2_y = bar_y + size * 0.036
    odraw.rounded_rectangle(
        [bar_cx - size * 0.056, bar2_y, bar_cx + size * 0.056, bar2_y + size * 0.013],
        radius=size * 0.0065,
        fill=(196, 146, 114, 185),
    )

    # Celebratory warm-gold floating sparkle top-right of album
    draw_four_point_star(odraw, book_x1 - size * 0.025, book_y0 + size * 0.022, size * 0.052, size * 0.014, (255, 246, 210, 255))
    draw_four_point_star(odraw, book_x1 - size * 0.025, book_y0 + size * 0.022, size * 0.030, size * 0.009, (255, 255, 250, 255))
    draw_four_point_star(odraw, book_x1 + size * 0.042, book_y0 + size * 0.085, size * 0.024, size * 0.007, (255, 244, 206, 235))
    canvas.alpha_composite(ornament)
    return canvas


def main() -> None:
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    APPICON_DIR.mkdir(parents=True, exist_ok=True)

    (ASSETS_DIR / "Contents.json").write_text(
        json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n",
        encoding="utf-8",
    )

    master = render_master(2048)
    images_meta = []
    hashes: dict[str, str] = {}
    for pt_size, scale, px_size, filename in SLOTS:
        resized = master.resize((px_size, px_size), Image.Resampling.LANCZOS)
        out_path = APPICON_DIR / filename
        resized.save(out_path, format="PNG", optimize=True)
        hashes[filename] = hashlib.sha256(out_path.read_bytes()).hexdigest()
        images_meta.append(
            {
                "filename": filename,
                "idiom": "mac",
                "scale": scale,
                "size": pt_size,
            }
        )

    contents = {
        "images": images_meta,
        "info": {"author": "xcode", "version": 1},
    }
    (APPICON_DIR / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")

    print("Generated AppIcon.appiconset successfully:")
    for name, digest in hashes.items():
        print(f"  {name}: {digest}")


if __name__ == "__main__":
    main()
