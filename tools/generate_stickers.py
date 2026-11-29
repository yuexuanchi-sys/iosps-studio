#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Deterministic generator for 12 original 256x256 RGBA transparent PNG birthday stickers (F-11).

All stickers are synthesized purely mathematically via signed distance fields (SDF)
with analytical anti-aliasing and authored for IOSPS (CC0-1.0 / MIT). Zero external
assets or third-party Python packages are required.
"""
from __future__ import annotations

import hashlib
import math
import struct
import zlib
from pathlib import Path
from typing import Callable

SIZE = 256


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = clamp((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def over(
    dst: tuple[float, float, float, float],
    src: tuple[float, float, float, float],
) -> tuple[float, float, float, float]:
    """Porter-Duff source-over compositing on straight RGBA floats in [0, 1]."""
    sr, sg, sb, sa = src
    if sa <= 0.0:
        return dst
    dr, dg, db, da = dst
    out_a = sa + da * (1.0 - sa)
    if out_a <= 1e-6:
        return (0.0, 0.0, 0.0, 0.0)
    inv = 1.0 / out_a
    return (
        (sr * sa + dr * da * (1.0 - sa)) * inv,
        (sg * sa + dg * da * (1.0 - sa)) * inv,
        (sb * sa + db * da * (1.0 - sa)) * inv,
        out_a,
    )


def cov(dist: float, aa: float = 0.012) -> float:
    return clamp(0.5 - dist / aa)


def sd_circle(x: float, y: float, cx: float, cy: float, r: float) -> float:
    return math.hypot(x - cx, y - cy) - r


def sd_ellipse(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
    dx = (x - cx) / rx
    dy = (y - cy) / ry
    d = math.hypot(dx, dy)
    return (d - 1.0) * min(rx, ry)


def sd_round_box(x: float, y: float, cx: float, cy: float, hx: float, hy: float, r: float) -> float:
    qx = abs(x - cx) - (hx - r)
    qy = abs(y - cy) - (hy - r)
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def sd_segment(x: float, y: float, ax: float, ay: float, bx: float, by: float) -> float:
    pax, pay = x - ax, y - ay
    bax, bay = bx - ax, by - ay
    denom = bax * bax + bay * bay
    h = clamp((pax * bax + pay * bay) / denom) if denom > 1e-9 else 0.0
    return math.hypot(pax - bax * h, pay - bay * h)


def sd_triangle(x: float, y: float, ax: float, ay: float, bx: float, by: float, cx: float, cy: float) -> float:
    e0x, e0y = bx - ax, by - ay
    e1x, e1y = cx - bx, cy - by
    e2x, e2y = ax - cx, ay - cy
    v0x, v0y = x - ax, y - ay
    v1x, v1y = x - bx, y - by
    v2x, v2y = x - cx, y - cy

    def proj(vx: float, vy: float, ex: float, ey: float) -> float:
        t = clamp((vx * ex + vy * ey) / max(1e-9, ex * ex + ey * ey))
        return math.hypot(vx - ex * t, vy - ey * t)

    d = min(proj(v0x, v0y, e0x, e0y), proj(v1x, v1y, e1x, e1y), proj(v2x, v2y, e2x, e2y))
    area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
    s = 1.0 if area >= 0.0 else -1.0
    c0 = s * (e0x * v0y - e0y * v0x)
    c1 = s * (e1x * v1y - e1y * v1x)
    c2 = s * (e2x * v2y - e2y * v2x)
    return -d if (c0 >= 0.0 and c1 >= 0.0 and c2 >= 0.0) else d


def sd_star5(x: float, y: float, cx: float, cy: float, r_outer: float, r_inner: float, rot: float = -math.pi / 2) -> float:
    dx, dy = x - cx, y - cy
    ang = math.atan2(dy, dx) - rot
    sector = 2.0 * math.pi / 5.0
    a = ((ang + sector * 0.5) % sector) - sector * 0.5
    px = math.hypot(dx, dy) * math.cos(abs(a))
    py = math.hypot(dx, dy) * math.sin(abs(a))
    ax, ay = r_outer, 0.0
    bx, by = r_inner * math.cos(sector * 0.5), r_inner * math.sin(sector * 0.5)
    # Distance to edge ab with inside/outside sign
    ex, ey = bx - ax, by - ay
    vx, vy = px - ax, py - ay
    t = clamp((vx * ex + vy * ey) / max(1e-9, ex * ex + ey * ey))
    dist = math.hypot(vx - ex * t, vy - ey * t)
    cross = ex * vy - ey * vx
    return -dist if cross > 0 else dist


def sd_sparkle4(x: float, y: float, cx: float, cy: float, radius: float) -> float:
    dx = abs(x - cx) / radius
    dy = abs(y - cy) / radius
    # Astroid-like concave 4-point star
    v = (dx ** 0.65) + (dy ** 0.65) - 1.0
    return v * radius * 0.55


def rot2(x: float, y: float, cx: float, cy: float, rad: float) -> tuple[float, float]:
    dx, dy = x - cx, y - cy
    c, s = math.cos(rad), math.sin(rad)
    return cx + dx * c - dy * s, cy + dx * s + dy * c


# --- 12 Original Birthday Stickers (normalized canvas [-1, 1] x [-1, 1], y down) ---


def sticker_birthday_cake(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Plate
    px = over(px, (0.95, 0.90, 0.84, cov(sd_ellipse(x, y, 0.0, 0.72, 0.78, 0.13))))
    px = over(px, (0.85, 0.77, 0.68, cov(sd_ellipse(x, y, 0.0, 0.72, 0.60, 0.07))))
    # Bottom cake tier
    d_bot = sd_round_box(x, y, 0.0, 0.45, 0.62, 0.24, 0.08)
    px = over(px, (0.96, 0.79, 0.56, cov(d_bot)))
    # Berry jam stripe
    d_jam = max(d_bot, abs(y - 0.48) - 0.045)
    px = over(px, (0.89, 0.34, 0.42, cov(d_jam)))
    # Bottom frosting drips
    drip_y = 0.27 + 0.045 * math.sin(x * 16.0)
    d_frost_b = max(d_bot, y - drip_y)
    px = over(px, (1.0, 0.96, 0.93, cov(d_frost_b)))
    # Top cake tier
    d_top = sd_round_box(x, y, 0.0, 0.04, 0.42, 0.20, 0.07)
    px = over(px, (0.98, 0.84, 0.62, cov(d_top)))
    # Top strawberry frosting
    drip_top = -0.05 + 0.04 * math.sin(x * 19.0 + 0.8)
    d_frost_t = max(d_top, y - drip_top)
    px = over(px, (0.97, 0.62, 0.70, cov(d_frost_t)))
    # Sprinkles on top frosting
    for sx, sy, col in [
        (-0.24, -0.10, (1.0, 0.84, 0.24)),
        (-0.08, -0.12, (0.36, 0.78, 0.88)),
        (0.11, -0.11, (1.0, 0.98, 0.96)),
        (0.24, -0.09, (0.98, 0.82, 0.26)),
    ]:
        px = over(px, (*col, cov(sd_circle(x, y, sx, sy, 0.028))))
    # Candle body
    d_candle = sd_round_box(x, y, 0.0, -0.32, 0.055, 0.19, 0.025)
    stripe = ((x + y) * 14.0) % 1.0 < 0.45
    c_col = (0.98, 0.44, 0.46) if stripe else (1.0, 0.97, 0.92)
    px = over(px, (*c_col, cov(d_candle)))
    # Flame halo + outer flame + core
    d_halo = sd_circle(x, y, 0.0, -0.64, 0.22)
    halo_a = clamp(1.0 - max(0.0, d_halo + 0.22) / 0.22) ** 2 * 0.42
    px = over(px, (1.0, 0.84, 0.34, halo_a))
    d_flame = sd_ellipse(x, y, 0.0, -0.63, 0.085 * (1.0 + 0.35 * (y + 0.63)), 0.145)
    px = over(px, (1.0, 0.62, 0.14, cov(d_flame)))
    d_core = sd_ellipse(x, y, 0.0, -0.60, 0.042, 0.075)
    px = over(px, (1.0, 0.96, 0.68, cov(d_core)))
    return px


def sticker_candle_glow(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Warm glow aura around flame
    r_glow = math.hypot(x, y + 0.44)
    aura = clamp(1.0 - r_glow / 0.46) ** 2 * 0.55
    px = over(px, (1.0, 0.84, 0.32, aura))
    # Holder base
    px = over(px, (0.90, 0.72, 0.32, cov(sd_round_box(x, y, 0.0, 0.76, 0.34, 0.08, 0.04))))
    # Tall striped candle
    d_body = sd_round_box(x, y, 0.0, 0.24, 0.16, 0.48, 0.05)
    band = ((x * 0.6 + y) * 5.0) % 1.0 < 0.45
    body_col = (0.95, 0.50, 0.58) if band else (1.0, 0.96, 0.88)
    # Soft 3D shading across width
    shade = 1.0 - 0.16 * max(0.0, x / 0.16)
    px = over(px, (body_col[0] * shade, body_col[1] * shade, body_col[2] * shade, cov(d_body)))
    # Melted wax drips
    px = over(px, (1.0, 0.97, 0.92, cov(sd_round_box(x, y, -0.10, -0.13, 0.04, 0.11, 0.038))))
    px = over(px, (1.0, 0.97, 0.92, cov(sd_round_box(x, y, 0.07, -0.17, 0.038, 0.08, 0.036))))
    # Wick
    px = over(px, (0.28, 0.22, 0.18, cov(sd_segment(x, y, 0.0, -0.24, 0.0, -0.32) - 0.015)))
    # Flame
    d_outer = sd_ellipse(x, y, 0.0, -0.49, 0.13 * (1.0 + 0.4 * (y + 0.49)), 0.22)
    px = over(px, (1.0, 0.58, 0.12, cov(d_outer)))
    d_inner = sd_ellipse(x, y, 0.0, -0.44, 0.068, 0.12)
    px = over(px, (1.0, 0.96, 0.64, cov(d_inner)))
    return px


def sticker_party_balloons(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Strings (curved)
    for sx, top_y, amp in [(-0.34, 0.04, 0.04), (0.34, 0.08, -0.04), (0.0, -0.06, 0.03)]:
        if y >= top_y and y <= 0.84:
            curve_x = sx * (1.0 - (y - top_y) * 0.55) + amp * math.sin((y - top_y) * 10.0)
            px = over(px, (0.58, 0.52, 0.48, cov(abs(x - curve_x) - 0.014)))
    # Three balloons (back left gold, back right sky, front center coral)
    specs = [
        (-0.35, -0.20, 0.30, 0.36, (0.96, 0.76, 0.24), -0.18),
        (0.35, -0.16, 0.30, 0.36, (0.34, 0.68, 0.92), 0.18),
        (0.0, -0.34, 0.34, 0.40, (0.93, 0.36, 0.44), 0.0),
    ]
    for cx, cy, rx, ry, col, ang in specs:
        rxp, ryp = rot2(x, y, cx, cy, ang)
        # Knot triangle
        d_knot = sd_triangle(rxp, ryp, cx, cy + ry - 0.02, cx - 0.06, cy + ry + 0.06, cx + 0.06, cy + ry + 0.06)
        px = over(px, (col[0] * 0.85, col[1] * 0.85, col[2] * 0.85, cov(d_knot)))
        # Balloon body
        d_b = sd_ellipse(rxp, ryp, cx, cy, rx, ry)
        px = over(px, (*col, cov(d_b)))
        # Glossy highlight
        d_hi = sd_ellipse(rxp, ryp, cx - rx * 0.36, cy - ry * 0.30, rx * 0.17, ry * 0.26)
        px = over(px, (1.0, 1.0, 1.0, cov(d_hi) * 0.48))
    return px


def sticker_gift_box(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Bow loops on top
    for side in (-1.0, 1.0):
        rx, ry = rot2(x, y, side * 0.22, -0.46, side * 0.35)
        d_loop = sd_ellipse(rx, ry, side * 0.22, -0.46, 0.22, 0.13)
        d_hole = sd_ellipse(rx, ry, side * 0.22, -0.46, 0.10, 0.05)
        px = over(px, (0.98, 0.78, 0.24, cov(max(d_loop, -d_hole))))
    # Box base
    d_base = sd_round_box(x, y, 0.0, 0.28, 0.56, 0.44, 0.07)
    px = over(px, (0.90, 0.32, 0.38, cov(d_base)))
    # Vertical & horizontal gold ribbons on base
    px = over(px, (0.98, 0.78, 0.24, cov(max(d_base, abs(x) - 0.11))))
    px = over(px, (0.98, 0.78, 0.24, cov(max(d_base, abs(y - 0.28) - 0.10))))
    # Lid shadow
    px = over(px, (0.55, 0.14, 0.20, cov(max(d_base, abs(y + 0.10) - 0.05)) * 0.35))
    # Box lid
    d_lid = sd_round_box(x, y, 0.0, -0.20, 0.64, 0.14, 0.06)
    px = over(px, (0.95, 0.40, 0.46, cov(d_lid)))
    px = over(px, (0.99, 0.83, 0.30, cov(max(d_lid, abs(x) - 0.12))))
    # Center bow knot
    px = over(px, (1.0, 0.86, 0.36, cov(sd_circle(x, y, 0.0, -0.38, 0.09))))
    return px


def sticker_golden_crown(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Three crown peaks
    d_left = sd_triangle(x, y, -0.70, -0.26, -0.58, 0.44, -0.06, 0.26)
    d_right = sd_triangle(x, y, 0.70, -0.26, 0.06, 0.26, 0.58, 0.44)
    d_mid = sd_triangle(x, y, 0.0, -0.52, -0.34, 0.44, 0.34, 0.44)
    d_band = sd_round_box(x, y, 0.0, 0.42, 0.60, 0.16, 0.07)
    d_crown = min(d_left, d_right, d_mid, d_band)
    # Metallic gold gradient
    g_t = clamp((y + 0.55) / 1.15)
    gold = (0.99 - 0.08 * g_t, 0.84 - 0.18 * g_t, 0.26 - 0.08 * g_t)
    px = over(px, (*gold, cov(d_crown)))
    # Lower rim highlight
    px = over(px, (0.86, 0.62, 0.14, cov(sd_round_box(x, y, 0.0, 0.51, 0.56, 0.045, 0.03))))
    # Pearl tips on peaks
    for tx, ty in [(-0.70, -0.28), (0.0, -0.54), (0.70, -0.28)]:
        px = over(px, (1.0, 0.92, 0.52, cov(sd_circle(x, y, tx, ty, 0.085))))
    # Jewels on band
    for jx, col in [(-0.32, (0.28, 0.66, 0.92)), (0.0, (0.90, 0.26, 0.36)), (0.32, (0.26, 0.72, 0.48))]:
        px = over(px, (1.0, 0.95, 0.78, cov(sd_circle(x, y, jx, 0.37, 0.085))))
        px = over(px, (*col, cov(sd_circle(x, y, jx, 0.37, 0.062))))
    return px


def sticker_warm_heart(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Exact Euclidean heart SDF (scaled & centered inside [-1, 1])
    scale = 1.38
    hx = abs(x) / scale
    hy = (-y / scale) + 0.50
    if hy + hx > 1.0:
        dist = (math.hypot(hx - 0.25, hy - 0.75) - math.sqrt(2.0) / 4.0) * scale
    else:
        d1 = math.hypot(hx, hy - 1.0)
        m = 0.5 * max(hx + hy, 0.0)
        d2 = math.hypot(hx - m, hy - m)
        sign = 1.0 if (hx - hy) >= 0.0 else -1.0
        dist = min(d1, d2) * sign * scale
    shade = clamp(1.0 - 0.16 * (y + 0.3))
    px = over(px, (0.94 * shade, 0.28 * shade, 0.40 * shade, cov(dist, aa=0.014)))
    # Glossy highlight
    rx, ry = rot2(x, y, -0.28, -0.22, -0.55)
    px = over(px, (1.0, 0.84, 0.88, cov(sd_ellipse(rx, ry, -0.28, -0.22, 0.14, 0.07)) * 0.62))
    # Little golden sparkle at top-right
    px = over(px, (1.0, 0.86, 0.34, cov(sd_sparkle4(x, y, 0.60, -0.52, 0.18))))
    return px


def sticker_star_sparkle(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Main 5-point star with warm border
    d_star = sd_star5(x, y, -0.06, 0.04, 0.66, 0.30)
    px = over(px, (0.94, 0.66, 0.14, cov(d_star - 0.035)))
    px = over(px, (1.0, 0.85, 0.28, cov(d_star)))
    # Inner bright star highlight
    d_inner = sd_star5(x, y, -0.09, -0.01, 0.34, 0.15)
    px = over(px, (1.0, 0.96, 0.66, cov(d_inner) * 0.65))
    # Two secondary 4-point sparkles
    px = over(px, (1.0, 0.88, 0.44, cov(sd_sparkle4(x, y, 0.62, -0.46, 0.24))))
    px = over(px, (0.99, 0.68, 0.72, cov(sd_sparkle4(x, y, 0.58, 0.50, 0.17))))
    return px


def sticker_party_hat(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Cone body
    d_cone = sd_triangle(x, y, 0.0, -0.68, -0.58, 0.64, 0.58, 0.64)
    px = over(px, (0.26, 0.64, 0.78, cov(d_cone)))
    # Polka dots clipped inside cone
    for dx, dy, r, col in [
        (-0.18, 0.28, 0.09, (1.0, 0.84, 0.26)),
        (0.20, 0.32, 0.085, (0.97, 0.48, 0.56)),
        (0.02, -0.02, 0.085, (1.0, 0.96, 0.88)),
        (-0.14, -0.26, 0.07, (0.97, 0.48, 0.56)),
        (0.14, -0.18, 0.065, (1.0, 0.84, 0.26)),
    ]:
        px = over(px, (*col, cov(max(d_cone, sd_circle(x, y, dx, dy, r)))))
    # Scalloped bottom trim
    for i in range(-4, 5):
        cx = i * 0.14
        col = (1.0, 0.84, 0.28) if i % 2 == 0 else (0.98, 0.94, 0.86)
        px = over(px, (*col, cov(sd_circle(x, y, cx, 0.65, 0.10))))
    # Fluffy pom-pom on top
    for ox, oy in [(0.0, -0.72), (-0.07, -0.68), (0.07, -0.68), (0.0, -0.63)]:
        px = over(px, (0.96, 0.42, 0.52, cov(sd_circle(x, y, ox, oy, 0.11))))
    px = over(px, (1.0, 0.72, 0.78, cov(sd_circle(x, y, -0.03, -0.74, 0.055)) * 0.7))
    return px


def sticker_cupcake(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Tapered wrapper (trapezoid via clipped box)
    half_w = 0.48 - max(0.0, y - 0.12) * 0.24
    d_wrap = max(abs(x) - half_w, abs(y - 0.44) - 0.32)
    pleat = 0.92 if (math.sin(x * 28.0) > 0) else 1.0
    px = over(px, (0.86 * pleat, 0.64 * pleat, 0.40 * pleat, cov(d_wrap)))
    # Layered pink cream swirls
    d_swirl1 = sd_ellipse(x, y, 0.0, 0.04, 0.56, 0.22)
    d_swirl2 = sd_ellipse(x, y, 0.0, -0.14, 0.44, 0.19)
    d_swirl3 = sd_ellipse(x, y, 0.0, -0.30, 0.28, 0.16)
    px = over(px, (0.98, 0.66, 0.74, cov(min(d_swirl1, d_swirl2, d_swirl3))))
    # Cream highlight arcs
    px = over(px, (1.0, 0.88, 0.92, cov(sd_ellipse(x, y, -0.18, -0.16, 0.12, 0.055)) * 0.65))
    # Sprinkles
    for sx, sy, col in [
        (-0.28, 0.05, (1.0, 0.86, 0.26)),
        (0.04, 0.02, (0.36, 0.78, 0.88)),
        (0.28, 0.04, (1.0, 0.98, 0.96)),
        (-0.12, -0.14, (0.48, 0.82, 0.54)),
        (0.16, -0.15, (1.0, 0.86, 0.26)),
    ]:
        px = over(px, (*col, cov(sd_circle(x, y, sx, sy, 0.032))))
    # Cherry stem & cherry on top
    px = over(px, (0.36, 0.56, 0.28, cov(sd_segment(x, y, 0.02, -0.56, 0.15, -0.78) - 0.018)))
    px = over(px, (0.88, 0.18, 0.28, cov(sd_circle(x, y, 0.0, -0.50, 0.13))))
    px = over(px, (1.0, 0.76, 0.80, cov(sd_circle(x, y, -0.045, -0.54, 0.038)) * 0.75))
    return px


def sticker_confetti_burst(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Party popper cone (bottom-left pointing to top-right)
    d_cone = sd_triangle(x, y, -0.72, 0.72, -0.34, -0.06, 0.08, 0.34)
    stripe = ((x - y) * 9.0) % 1.0 < 0.45
    cone_col = (0.98, 0.78, 0.24) if stripe else (0.94, 0.42, 0.48)
    px = over(px, (*cone_col, cov(d_cone)))
    # Streamers
    px = over(px, (0.34, 0.70, 0.92, cov(sd_segment(x, y, -0.08, 0.08, 0.56, -0.22) - 0.028)))
    px = over(px, (0.96, 0.42, 0.54, cov(sd_segment(x, y, -0.14, 0.02, 0.22, -0.62) - 0.028)))
    px = over(px, (0.36, 0.76, 0.52, cov(sd_segment(x, y, 0.02, 0.16, 0.66, 0.22) - 0.026)))
    # Colorful confetti dots & stars
    for cx, cy, r, col in [
        (0.36, -0.48, 0.085, (1.0, 0.82, 0.24)),
        (0.64, -0.02, 0.075, (0.95, 0.38, 0.48)),
        (-0.02, -0.44, 0.07, (0.34, 0.72, 0.94)),
        (0.42, 0.42, 0.075, (1.0, 0.82, 0.24)),
        (0.18, -0.18, 0.065, (0.98, 0.64, 0.78)),
    ]:
        px = over(px, (*col, cov(sd_circle(x, y, cx, cy, r))))
    px = over(px, (1.0, 0.86, 0.32, cov(sd_sparkle4(x, y, 0.66, -0.52, 0.20))))
    return px


def sticker_flower_blossom(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Two mint leaves behind petals
    for lx, ly, ang in [(-0.46, 0.46, -0.6), (0.46, 0.44, 0.6)]:
        rx, ry = rot2(x, y, lx, ly, ang)
        px = over(px, (0.34, 0.70, 0.46, cov(sd_ellipse(rx, ry, lx, ly, 0.28, 0.14))))
    # 5 pastel sakura petals
    for i in range(5):
        ang = -math.pi / 2.0 + i * (2.0 * math.pi / 5.0)
        pcx, pcy = math.cos(ang) * 0.36, math.sin(ang) * 0.36
        rx, ry = rot2(x, y, pcx, pcy, ang)
        d_petal = sd_ellipse(rx, ry, pcx, pcy, 0.36, 0.24)
        px = over(px, (0.99, 0.72, 0.80, cov(d_petal)))
        d_tint = sd_ellipse(rx, ry, pcx * 0.72, pcy * 0.72, 0.18, 0.11)
        px = over(px, (0.96, 0.50, 0.64, cov(d_tint) * 0.45))
    # Warm golden center
    px = over(px, (0.99, 0.80, 0.24, cov(sd_circle(x, y, 0.0, 0.0, 0.22))))
    px = over(px, (1.0, 0.93, 0.58, cov(sd_circle(x, y, -0.05, -0.05, 0.09)) * 0.75))
    return px


def sticker_birthday_badge(x: float, y: float) -> tuple[float, float, float, float]:
    px = (0.0, 0.0, 0.0, 0.0)
    # Two ribbon tails at bottom
    for side in (-1.0, 1.0):
        rx, ry = rot2(x, y, side * 0.22, 0.52, side * 0.22)
        d_tail = sd_round_box(rx, ry, side * 0.22, 0.52, 0.14, 0.34, 0.02)
        # V-notch at bottom
        d_notch = sd_triangle(rx, ry, side * 0.22, 0.72, side * 0.22 - 0.16, 0.92, side * 0.22 + 0.16, 0.92)
        px = over(px, (0.86, 0.28, 0.36, cov(max(d_tail, -d_notch))))
    # Scalloped golden seal (12 lobes)
    ang = math.atan2(y + 0.12, x)
    r = math.hypot(x, y + 0.12)
    scallop_r = 0.56 + 0.055 * math.cos(ang * 12.0)
    px = over(px, (0.98, 0.78, 0.24, cov(r - scallop_r)))
    # Inner warm cream ring & coral center
    px = over(px, (1.0, 0.96, 0.88, cov(r - 0.45)))
    px = over(px, (0.92, 0.36, 0.44, cov(r - 0.39)))
    # Center bright golden star
    px = over(px, (1.0, 0.88, 0.34, cov(sd_star5(x, y, 0.0, -0.12, 0.28, 0.12))))
    return px


STICKERS: list[tuple[str, Callable[[float, float], tuple[float, float, float, float]]]] = [
    ("birthday-cake", sticker_birthday_cake),
    ("candle-glow", sticker_candle_glow),
    ("party-balloons", sticker_party_balloons),
    ("gift-box", sticker_gift_box),
    ("golden-crown", sticker_golden_crown),
    ("warm-heart", sticker_warm_heart),
    ("star-sparkle", sticker_star_sparkle),
    ("party-hat", sticker_party_hat),
    ("cupcake", sticker_cupcake),
    ("confetti-burst", sticker_confetti_burst),
    ("flower-blossom", sticker_flower_blossom),
    ("birthday-badge", sticker_birthday_badge),
]


def encode_rgba_png(width: int, height: int, rgba: bytes) -> bytes:
    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)  # Filter type 0 (None)
        raw_rows.extend(rgba[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)  # 8-bit RGBA
    idat = zlib.compress(bytes(raw_rows), level=9)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def render_sticker(fn: Callable[[float, float], tuple[float, float, float, float]]) -> bytes:
    buf = bytearray(SIZE * SIZE * 4)
    inv_half = 2.0 / SIZE
    idx = 0
    for py in range(SIZE):
        y = (py + 0.5) * inv_half - 1.0
        for px in range(SIZE):
            x = (px + 0.5) * inv_half - 1.0
            r, g, b, a = fn(x, y)
            buf[idx] = int(clamp(r) * 255.0 + 0.5)
            buf[idx + 1] = int(clamp(g) * 255.0 + 0.5)
            buf[idx + 2] = int(clamp(b) * 255.0 + 0.5)
            buf[idx + 3] = int(clamp(a) * 255.0 + 0.5)
            idx += 4
    return encode_rgba_png(SIZE, SIZE, bytes(buf))


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "app" / "Resources" / "Stickers"
    out_dir.mkdir(parents=True, exist_ok=True)
    total_bytes = 0
    for slug, fn in STICKERS:
        png = render_sticker(fn)
        target = out_dir / f"{slug}.png"
        target.write_bytes(png)
        digest = hashlib.sha256(png).hexdigest()
        total_bytes += len(png)
        print(f"{slug}.png  {len(png):6d} B  sha256={digest}")
    print(f"Generated {len(STICKERS)} stickers, total {total_bytes:,} bytes ({total_bytes / 1024:.1f} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
