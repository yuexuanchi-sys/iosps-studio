#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Deterministic generator for 12 original 17x17x17 3D .cube LUTs for IOSPS (F-09).

All color transformations are pure mathematical sRGB mappings authored for IOSPS
(CC0-1.0 / MIT) with zero third-party LUT assets or external dependencies.
"""
from __future__ import annotations

import hashlib
import math
from pathlib import Path
from typing import Callable

SIZE = 17


def clamp(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def luma(r: float, g: float, b: float) -> float:
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def apply_saturation(r: float, g: float, b: float, factor: float) -> tuple[float, float, float]:
    y = luma(r, g, b)
    return (
        clamp(y + (r - y) * factor),
        clamp(y + (g - y) * factor),
        clamp(y + (b - y) * factor),
    )


def s_curve(v: float, strength: float) -> float:
    """Smooth centered S-curve: strength > 0 increases contrast, < 0 softens it."""
    centered = v - 0.5
    curved = 0.5 + centered * (1.0 + strength * (1.0 - 4.0 * centered * centered))
    return clamp(curved)


def grade_warm_paper(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 0.94)
    r = s_curve(r, -0.06) * 1.07 + 0.025
    g = s_curve(g, -0.06) * 1.01 + 0.020
    b = s_curve(b, -0.06) * 0.87 + 0.015
    return clamp(r), clamp(g), clamp(b)


def grade_birthday_candle(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 1.08)
    r = s_curve(r, 0.14) * 1.13 + 0.02
    g = s_curve(g, 0.10) * 1.02 + 0.01
    b = s_curve(b, 0.12) * 0.78
    return clamp(r), clamp(g), clamp(b)


def grade_sunny_afternoon(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 1.12)
    r = (r ** 0.90) * 1.06 + 0.03
    g = (g ** 0.92) * 1.03 + 0.02
    b = (b ** 0.96) * 0.95 + 0.01
    return clamp(r), clamp(g), clamp(b)


def grade_sakura_pastel(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 0.84)
    r = 0.055 + s_curve(r, -0.18) * 0.95 + 0.045 * (r ** 0.8)
    g = 0.045 + s_curve(g, -0.18) * 0.90
    b = 0.055 + s_curve(b, -0.18) * 0.94 + 0.025 * (b ** 0.8)
    return clamp(r), clamp(g), clamp(b)


def grade_kodak_gold(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 1.18)
    r = s_curve(r, 0.18) * 1.09 + 0.015
    g = s_curve(g, 0.16) * 1.04 + 0.010
    b = s_curve(b, 0.14) * 0.84 + 0.012
    return clamp(r), clamp(g), clamp(b)


def grade_fuji_fresh(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 1.04)
    y = luma(r, g, b)
    shadow_w = (1.0 - y) ** 2
    r = s_curve(r, 0.06) * 0.95
    g = s_curve(g, 0.08) * 1.04 + 0.03 * shadow_w
    b = s_curve(b, 0.08) * 1.05 + 0.045 * shadow_w
    return clamp(r), clamp(g), clamp(b)


def grade_sunset_glow(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 1.15)
    y = luma(r, g, b)
    hi = y * y
    sh = (1.0 - y) ** 2
    r = s_curve(r, 0.15) * 1.06 + 0.10 * hi - 0.03 * sh
    g = s_curve(g, 0.12) * 0.98 + 0.04 * hi - 0.02 * sh
    b = s_curve(b, 0.12) * 0.86 - 0.07 * hi + 0.09 * sh
    return clamp(r), clamp(g), clamp(b)


def grade_vintage_fade(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 0.72)
    r = 0.095 + r * 0.86 * 1.04
    g = 0.085 + g * 0.84 * 0.99
    b = 0.075 + b * 0.80 * 0.88
    return clamp(r), clamp(g), clamp(b)


def grade_nordic_cool(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 0.82)
    r = s_curve(r, 0.10) * 0.84
    g = s_curve(g, 0.10) * 0.97 + 0.01
    b = s_curve(b, 0.10) * 1.14 + 0.03
    return clamp(r), clamp(g), clamp(b)


def grade_forest_mood(r: float, g: float, b: float) -> tuple[float, float, float]:
    r, g, b = apply_saturation(r, g, b, 0.88)
    r = s_curve(r ** 1.12, 0.14) * 0.88
    g = s_curve(g ** 1.06, 0.12) * 1.03 + 0.015
    b = s_curve(b ** 1.14, 0.14) * 0.90
    return clamp(r), clamp(g), clamp(b)


def grade_classic_bw(r: float, g: float, b: float) -> tuple[float, float, float]:
    # Classic red-weighted silver gelatin monochrome.
    y = clamp(0.32 * r + 0.56 * g + 0.12 * b)
    y = s_curve(y, 0.34)
    return y, y, y


def grade_warm_sepia(r: float, g: float, b: float) -> tuple[float, float, float]:
    y = clamp(0.30 * r + 0.58 * g + 0.12 * b)
    y = s_curve(y, 0.08)
    ro = clamp(0.04 + y * 1.04)
    go = clamp(0.02 + y * 0.92)
    bo = clamp(0.00 + y * 0.74)
    return ro, go, bo


PRESETS: list[tuple[str, str, Callable[[float, float, float], tuple[float, float, float]]]] = [
    ("warm-paper", "IOSPS Warm Paper", grade_warm_paper),
    ("birthday-candle", "IOSPS Birthday Candle", grade_birthday_candle),
    ("sunny-afternoon", "IOSPS Sunny Afternoon", grade_sunny_afternoon),
    ("sakura-pastel", "IOSPS Sakura Pastel", grade_sakura_pastel),
    ("kodak-gold", "IOSPS Kodak Gold", grade_kodak_gold),
    ("fuji-fresh", "IOSPS Fuji Fresh", grade_fuji_fresh),
    ("sunset-glow", "IOSPS Sunset Glow", grade_sunset_glow),
    ("vintage-fade", "IOSPS Vintage Fade", grade_vintage_fade),
    ("nordic-cool", "IOSPS Nordic Cool", grade_nordic_cool),
    ("forest-mood", "IOSPS Forest Mood", grade_forest_mood),
    ("classic-bw", "IOSPS Classic BW", grade_classic_bw),
    ("warm-sepia", "IOSPS Warm Sepia", grade_warm_sepia),
]


def write_cube(path: Path, title: str, fn: Callable[[float, float, float], tuple[float, float, float]]) -> str:
    lines = [
        f'TITLE "{title}"',
        f"LUT_3D_SIZE {SIZE}",
        "DOMAIN_MIN 0.0 0.0 0.0",
        "DOMAIN_MAX 1.0 1.0 1.0",
    ]
    denom = float(SIZE - 1)
    for bi in range(SIZE):
        b = bi / denom
        for gi in range(SIZE):
            g = gi / denom
            for ri in range(SIZE):
                r = ri / denom
                ro, go, bo = fn(r, g, b)
                lines.append(f"{ro:.4f} {go:.4f} {bo:.4f}")
    payload = ("\n".join(lines) + "\n").encode("ascii")
    path.write_bytes(payload)
    return hashlib.sha256(payload).hexdigest()


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "app" / "Resources" / "LUTs"
    out_dir.mkdir(parents=True, exist_ok=True)
    total_bytes = 0
    for slug, title, fn in PRESETS:
        target = out_dir / f"{slug}.cube"
        digest = write_cube(target, title, fn)
        size = target.stat().st_size
        total_bytes += size
        print(f"{slug}.cube  {size:7d} B  sha256={digest}")
    print(f"Generated {len(PRESETS)} LUTs, total {total_bytes:,} bytes ({total_bytes / 1024:.1f} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
