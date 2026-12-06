#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Deterministically fetches pinned permissive open-source creative assets for IOSPS
and generates full SPDX license notices + SHA-256 manifests.

Sources (all verified permissive licenses allowed by CLAUDE.md):
1. microsoft/fluentui-emoji (MIT) @ 1ffb34c752ecf5d402f04cfb4b392c77f57c54bc
2. googlefonts/noto-emoji (Apache-2.0 for image assets) @ 99701e07d3d1fe1bdbcdb14964547f0fd592966f
3. darkyboys/gtg-color-grading (CC0-1.0) @ 62fe12d95099b6ce4b0e495e80a13b3f85e23017
"""
from __future__ import annotations

import hashlib
import json
import math
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSET_PACKS = ROOT / "app" / "Resources" / "AssetPacks"
NOTICES = ROOT / "app" / "Resources" / "Notices"

FLUENT_COMMIT = "1ffb34c752ecf5d402f04cfb4b392c77f57c54bc"
FLUENT_ITEMS = [
    ("fluent-party-popper", "拉花礼炮", "Party popper", "party_popper_3d.png"),
    ("fluent-sparkles", "闪耀星芒", "Sparkles", "sparkles_3d.png"),
    ("fluent-wrapped-gift", "蝴蝶结礼物", "Wrapped gift", "wrapped_gift_3d.png"),
    ("fluent-balloon", "红气球", "Balloon", "balloon_3d.png"),
    ("fluent-confetti-ball", "彩球礼花", "Confetti ball", "confetti_ball_3d.png"),
    ("fluent-glowing-star", "许愿星星", "Glowing star", "glowing_star_3d.png"),
    ("fluent-camera-flash", "闪光相机", "Camera with flash", "camera_with_flash_3d.png"),
    ("fluent-clapper-board", "电影场记板", "Clapper board", "clapper_board_3d.png"),
    ("fluent-cherry-blossom", "粉嫩樱花", "Cherry blossom", "cherry_blossom_3d.png"),
    ("fluent-sun-face", "暖阳笑脸", "Sun with face", "sun_with_face_3d.png"),
    ("fluent-sparkling-heart", "闪光爱心", "Sparkling heart", "sparkling_heart_3d.png"),
    ("fluent-rainbow", "晴空彩虹", "Rainbow", "rainbow_3d.png"),
]

NOTO_COMMIT = "99701e07d3d1fe1bdbcdb14964547f0fd592966f"
NOTO_ITEMS = [
    ("noto-birthday-cake", "庆生蛋糕", "emoji_u1f382.png"),
    ("noto-wrapped-gift", "惊喜礼盒", "emoji_u1f381.png"),
    ("noto-balloon", "节日气球", "emoji_u1f388.png"),
    ("noto-party-popper", "庆祝礼花", "emoji_u1f389.png"),
    ("noto-cherry-blossom", "春日花瓣", "emoji_u1f338.png"),
    ("noto-glowing-star", "金色星辰", "emoji_u1f31f.png"),
    ("noto-clapper-board", "剪辑场记", "emoji_u1f3ac.png"),
    ("noto-musical-note", "跃动音符", "emoji_u1f3b5.png"),
]

GTG_COMMIT = "62fe12d95099b6ce4b0e495e80a13b3f85e23017"
GTG_ITEMS = [
    (
        "gtg-color-science",
        "电影青橙",
        "柔和青橙色调与自然肤色过渡，适合日常人像与旅拍",
        "GTG Color Science.cube",
        [0.25, 0.54, 0.56],
    ),
    (
        "gtg-color-science-v2",
        "雨夜胶片",
        "高光偏清冷电影感，适合阴雨街拍与夜间回忆",
        "GTG Color Science v2.cube",
        [0.34, 0.48, 0.64],
    ),
    (
        "gtg-desaturator",
        "暖色留彩",
        "低饱和压静背景并保留温暖橙金色调，突出烛光与人像",
        "GTG Color Science Desaturator.cube",
        [0.72, 0.55, 0.42],
    ),
]


def fetch_bytes(url: str) -> bytes:
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "IOSPS-AssetFetcher/1.0 (+https://github.com/yuexuanchi-sys/iosps-studio)"},
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def sha256_hex(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def parse_cube_3d(text: str) -> tuple[int, list[tuple[float, float, float]]]:
    dim = None
    domain_min = (0.0, 0.0, 0.0)
    domain_max = (1.0, 1.0, 1.0)
    entries: list[tuple[float, float, float]] = []
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        head = parts[0].upper()
        if head == "TITLE":
            continue
        if head == "DOMAIN_MIN" and len(parts) == 4:
            domain_min = (float(parts[1]), float(parts[2]), float(parts[3]))
            continue
        if head == "DOMAIN_MAX" and len(parts) == 4:
            domain_max = (float(parts[1]), float(parts[2]), float(parts[3]))
            continue
        if head == "LUT_3D_SIZE" and len(parts) == 2:
            dim = int(parts[1])
            continue
        if len(parts) >= 3:
            r, g, b = float(parts[0]), float(parts[1]), float(parts[2])
            r = (r - domain_min[0]) / max(1e-9, domain_max[0] - domain_min[0])
            g = (g - domain_min[1]) / max(1e-9, domain_max[1] - domain_min[1])
            b = (b - domain_min[2]) / max(1e-9, domain_max[2] - domain_min[2])
            entries.append((min(1.0, max(0.0, r)), min(1.0, max(0.0, g)), min(1.0, max(0.0, b))))
    if dim is None or len(entries) != dim * dim * dim:
        raise ValueError(f"Invalid 3D cube: dim={dim}, count={len(entries)}")
    return dim, entries


def resample_cube_3d(dim: int, entries: list[tuple[float, float, float]], target_dim: int) -> str:
    """Exact trilinear resampling from dim^3 to target_dim^3 (R fastest, G middle, B slowest)."""
    def at(ri: int, gi: int, bi: int) -> tuple[float, float, float]:
        return entries[ri + dim * (gi + dim * bi)]

    out_lines = [
        f"# Resampled deterministically from {dim}^3 CC0 upstream to {target_dim}^3 for macOS CIColorCube compatibility",
        f"LUT_3D_SIZE {target_dim}",
        "DOMAIN_MIN 0.0 0.0 0.0",
        "DOMAIN_MAX 1.0 1.0 1.0",
    ]
    scale = (dim - 1) / (target_dim - 1)
    for b_idx in range(target_dim):
        bf = b_idx * scale
        b0 = int(math.floor(bf))
        b1 = min(dim - 1, b0 + 1)
        bt = bf - b0
        for g_idx in range(target_dim):
            gf = g_idx * scale
            g0 = int(math.floor(gf))
            g1 = min(dim - 1, g0 + 1)
            gt = gf - g0
            for r_idx in range(target_dim):
                rf = r_idx * scale
                r0 = int(math.floor(rf))
                r1 = min(dim - 1, r0 + 1)
                rt = rf - r0

                c000 = at(r0, g0, b0)
                c100 = at(r1, g0, b0)
                c010 = at(r0, g1, b0)
                c110 = at(r1, g1, b0)
                c001 = at(r0, g0, b1)
                c101 = at(r1, g0, b1)
                c011 = at(r0, g1, b1)
                c111 = at(r1, g1, b1)

                rgb = []
                for ch in range(3):
                    c00 = c000[ch] * (1 - rt) + c100[ch] * rt
                    c10 = c010[ch] * (1 - rt) + c110[ch] * rt
                    c01 = c001[ch] * (1 - rt) + c101[ch] * rt
                    c11 = c011[ch] * (1 - rt) + c111[ch] * rt
                    c0 = c00 * (1 - gt) + c10 * gt
                    c1 = c01 * (1 - gt) + c11 * gt
                    val = min(1.0, max(0.0, c0 * (1 - bt) + c1 * bt))
                    rgb.append(val)
                out_lines.append(f"{rgb[0]:.6f} {rgb[1]:.6f} {rgb[2]:.6f}")
    return "\n".join(out_lines) + "\n"


def main() -> None:
    fluent_dir = ASSET_PACKS / "fluentui-emoji"
    noto_dir = ASSET_PACKS / "noto-emoji"
    gtg_dir = ASSET_PACKS / "gtg-color-grading"
    for d in (fluent_dir, noto_dir, gtg_dir):
        d.mkdir(parents=True, exist_ok=True)

    # 1. Fluent Emoji (MIT)
    fluent_license = fetch_bytes(
        f"https://raw.githubusercontent.com/microsoft/fluentui-emoji/{FLUENT_COMMIT}/LICENSE"
    ).decode("utf-8")
    fluent_records = []
    fluent_manifest_items = []
    for item_id, zh_name, folder, filename in FLUENT_ITEMS:
        rel_upstream = f"assets/{folder}/3D/{filename}"
        encoded_path = urllib.parse.quote(rel_upstream, safe="/")
        url = f"https://raw.githubusercontent.com/microsoft/fluentui-emoji/{FLUENT_COMMIT}/{encoded_path}"
        data = fetch_bytes(url)
        assert data[:8] == b"\x89PNG\r\n\x1a\n", f"Not PNG: {url}"
        out_path = fluent_dir / f"{item_id}.png"
        out_path.write_bytes(data)
        digest = sha256_hex(data)
        fluent_records.append(f"- app/Resources/AssetPacks/fluentui-emoji/{item_id}.png <- {rel_upstream} (SHA-256: {digest})")
        fluent_manifest_items.append({
            "id": item_id,
            "name": zh_name,
            "sourceID": "fluentui-emoji",
            "relativePath": f"fluentui-emoji/{item_id}.png",
            "license": "MIT",
            "sha256": digest,
        })
        print(f"FLUENT saved {item_id}.png ({len(data)} B)")

    fluent_notice = (
        "Microsoft Fluent Emoji 3D Sticker Pack\n"
        f"Upstream: https://github.com/microsoft/fluentui-emoji/tree/{FLUENT_COMMIT}\n"
        "SPDX License: MIT\n"
        "Redistribution condition: Retain the Microsoft Corporation copyright notice and MIT license text below.\n"
        "Note: No Microsoft trademarks or brand logos are included; artwork files are redistributed verbatim.\n\n"
        "Included PNG files:\n"
        + "\n".join(fluent_records)
        + "\n\n---\n\n"
        + fluent_license.strip()
        + "\n"
    )
    (NOTICES / "fluentui-emoji.txt").write_text(fluent_notice, encoding="utf-8", newline="\n")

    # 2. Google Noto Emoji (Apache-2.0 for image assets)
    noto_license = fetch_bytes(
        f"https://raw.githubusercontent.com/googlefonts/noto-emoji/{NOTO_COMMIT}/LICENSE"
    ).decode("utf-8")
    noto_records = []
    noto_manifest_items = []
    for item_id, zh_name, filename in NOTO_ITEMS:
        rel_upstream = f"2D/png/512/{filename}"
        url = f"https://raw.githubusercontent.com/googlefonts/noto-emoji/{NOTO_COMMIT}/{rel_upstream}"
        data = fetch_bytes(url)
        assert data[:8] == b"\x89PNG\r\n\x1a\n", f"Not PNG: {url}"
        out_path = noto_dir / f"{item_id}.png"
        out_path.write_bytes(data)
        digest = sha256_hex(data)
        noto_records.append(f"- app/Resources/AssetPacks/noto-emoji/{item_id}.png <- {rel_upstream} (SHA-256: {digest})")
        noto_manifest_items.append({
            "id": item_id,
            "name": zh_name,
            "sourceID": "noto-emoji",
            "relativePath": f"noto-emoji/{item_id}.png",
            "license": "Apache-2.0",
            "sha256": digest,
        })
        print(f"NOTO saved {item_id}.png ({len(data)} B)")

    noto_notice = (
        "Google Noto Emoji PNG Sticker Pack (2D/png/512)\n"
        f"Upstream: https://github.com/googlefonts/noto-emoji/tree/{NOTO_COMMIT}\n"
        "SPDX License: Apache-2.0 (per upstream README: image resources in 2D/png/ are licensed under Apache License 2.0)\n"
        "Redistribution condition: Retain the Apache License 2.0 text and attribution; files are redistributed verbatim.\n\n"
        "Included PNG files:\n"
        + "\n".join(noto_records)
        + "\n\n---\n\n"
        + noto_license.strip()
        + "\n"
    )
    (NOTICES / "noto-emoji.txt").write_text(noto_notice, encoding="utf-8", newline="\n")

    # 3. GTG Color Grading LUTs (CC0-1.0)
    gtg_license = fetch_bytes(
        f"https://raw.githubusercontent.com/darkyboys/gtg-color-grading/{GTG_COMMIT}/LICENSE"
    ).decode("utf-8")
    gtg_records = []
    gtg_manifest_items = []
    for item_id, zh_name, subtitle, upstream_name, swatch in GTG_ITEMS:
        encoded = urllib.parse.quote(upstream_name)
        url = f"https://raw.githubusercontent.com/darkyboys/gtg-color-grading/{GTG_COMMIT}/{encoded}"
        raw_bytes = fetch_bytes(url)
        upstream_sha = sha256_hex(raw_bytes)
        dim, entries = parse_cube_3d(raw_bytes.decode("utf-8"))
        resampled_text = resample_cube_3d(dim, entries, target_dim=17)
        out_bytes = resampled_text.encode("utf-8")
        out_path = gtg_dir / f"{item_id}.cube"
        out_path.write_bytes(out_bytes)
        out_sha = sha256_hex(out_bytes)
        gtg_records.append(
            f"- app/Resources/AssetPacks/gtg-color-grading/{item_id}.cube "
            f"<- {upstream_name} ({dim}^3 upstream SHA-256: {upstream_sha}; "
            f"17^3 resampled SHA-256: {out_sha})"
        )
        gtg_manifest_items.append({
            "id": item_id,
            "name": zh_name,
            "subtitle": subtitle,
            "sourceID": "gtg-color-grading",
            "relativePath": f"gtg-color-grading/{item_id}.cube",
            "license": "CC0-1.0",
            "swatchRGB": swatch,
            "sha256": out_sha,
            "upstreamSHA256": upstream_sha,
        })
        print(f"GTG saved {item_id}.cube (upstream {dim}^3 {len(raw_bytes)} B -> 17^3 {len(out_bytes)} B)")

    gtg_notice = (
        "GTG Color Grading 3D LUT Pack\n"
        f"Upstream: https://github.com/darkyboys/gtg-color-grading/tree/{GTG_COMMIT}\n"
        "SPDX License: CC0-1.0 (Creative Commons Zero v1.0 Universal Public Domain Dedication)\n"
        "Modification note: Resampled deterministically from upstream 65^3 .cube to 17^3 .cube via exact trilinear interpolation\n"
        "for macOS Core Image CIColorCube (max dimension 64) compatibility and compact offline app packaging.\n\n"
        "Included .cube LUT files:\n"
        + "\n".join(gtg_records)
        + "\n\n---\n\n"
        + gtg_license.strip()
        + "\n"
    )
    (NOTICES / "gtg-color-grading.txt").write_text(gtg_notice, encoding="utf-8", newline="\n")

    # 4. Write bundled AssetPacks catalog JSON (schemaVersion 1)
    catalog = {
        "schemaVersion": 1,
        "sources": [
            {
                "id": "iosps-builtin",
                "name": "拾光簿内置",
                "license": "CC0-1.0 / MIT",
                "version": "2026-12-05",
                "upstreamURL": "https://github.com/yuexuanchi-sys/iosps-studio",
                "summary": "拾光簿原创生日贴纸、12 套调色 LUT、短片与贺卡模板及 4 首原创配乐。",
            },
            {
                "id": "fluentui-emoji",
                "name": "Fluent 3D 表情贴纸",
                "license": "MIT",
                "version": FLUENT_COMMIT[:12],
                "upstreamURL": f"https://github.com/microsoft/fluentui-emoji/tree/{FLUENT_COMMIT}",
                "summary": "Microsoft 开源 MIT 3D 透明贴纸精选（12 枚），离线随包可用。",
            },
            {
                "id": "noto-emoji",
                "name": "Noto 彩色表情贴纸",
                "license": "Apache-2.0",
                "version": NOTO_COMMIT[:12],
                "upstreamURL": f"https://github.com/googlefonts/noto-emoji/tree/{NOTO_COMMIT}",
                "summary": "Google Noto Emoji 开源 Apache-2.0 高清贴纸精选（8 枚），离线随包可用。",
            },
            {
                "id": "gtg-color-grading",
                "name": "GTG 电影级 LUT",
                "license": "CC0-1.0",
                "version": GTG_COMMIT[:12],
                "upstreamURL": f"https://github.com/darkyboys/gtg-color-grading/tree/{GTG_COMMIT}",
                "summary": "公有领域 CC0-1.0 电影感 3D LUT（3 套），修图、回忆短片与视频剪辑通用。",
            },
        ],
        "stickers": fluent_manifest_items + noto_manifest_items,
        "luts": gtg_manifest_items,
    }
    (ASSET_PACKS / "catalog.json").write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print("Done! Catalog written to", ASSET_PACKS / "catalog.json")


if __name__ == "__main__":
    main()
