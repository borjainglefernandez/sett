#!/usr/bin/env python3
"""Build numbered Zenith emblems from the badge's detachable crown prong.

The shipped Zenith art reserves a dark band above its crown rail. This helper
extracts the authored Zenith-I prong, clears that band, and repeats the same
high-quality marker once per rank. Zenith II, III, IV, ... therefore need no
additional image-generation pass.

Examples:
    python3 tools/build_zenith_variants.py --levels 1-5
    python3 tools/build_zenith_variants.py --levels 2,4,7 --out-dir output/zenith
    python3 tools/build_zenith_variants.py --prong-out /tmp/zenith-prong.png
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageChops


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = ROOT / "Sett" / "Assets.xcassets" / "Form_zenith.imageset" / "art.png"
DEFAULT_OUT = ROOT / "output" / "generated" / "zenith-ranks"


def parse_levels(value: str) -> list[int]:
    """Parse comma-separated ranks and inclusive ranges such as ``1-5,8``."""
    levels: set[int] = set()
    for raw_part in value.split(","):
        part = raw_part.strip()
        if not part:
            continue
        if "-" in part:
            start_raw, end_raw = part.split("-", 1)
            start, end = int(start_raw), int(end_raw)
            if end < start:
                start, end = end, start
            levels.update(range(start, end + 1))
        else:
            levels.add(int(part))
    if not levels or min(levels) < 1:
        raise argparse.ArgumentTypeError("Zenith levels must be positive integers")
    return sorted(levels)


def extract_zenith_prong(source: Path) -> tuple[Image.Image, tuple[int, int, int], int]:
    """Return the authored top marker as RGBA, its matte color, and crown-band edge."""
    with Image.open(source) as opened:
        image = opened.convert("RGB")
    width, height = image.size
    if width != height:
        raise ValueError(f"Zenith source must be square, got {width}x{height}")

    background = image.getpixel((0, 0))
    erase_bottom = round(height * 0.205)
    band = image.crop((0, 0, width, erase_bottom))
    matte = Image.new("RGB", band.size, background)
    difference = ImageChops.difference(band, matte).convert("L")
    # Ignore compression/noise in the matte while retaining the prong's soft glow.
    subject = difference.point(lambda value: 255 if value > 12 else 0)
    bbox = subject.getbbox()
    if bbox is None:
        raise ValueError("no detachable Zenith prong found in the top crown band")

    pad = max(2, round(width * 0.012))
    left = max(0, bbox[0] - pad)
    top = max(0, bbox[1] - pad)
    right = min(width, bbox[2] + pad)
    bottom = min(erase_bottom, bbox[3] + pad)
    marker_rgb = band.crop((left, top, right, bottom))
    marker_matte = Image.new("RGB", marker_rgb.size, background)
    marker_difference = ImageChops.difference(marker_rgb, marker_matte).convert("L")
    alpha = marker_difference.point(
        lambda value: 0 if value <= 3 else min(255, value * 5)
    )
    marker = marker_rgb.convert("RGBA")
    marker.putalpha(alpha)
    return marker, background, erase_bottom


def save_zenith_prong(source: Path, output: Path) -> Path:
    """Export the tight transparent marker used by the app's live rank overlay."""
    marker, _, _ = extract_zenith_prong(source)
    output.parent.mkdir(parents=True, exist_ok=True)
    marker.save(output, format="PNG", optimize=True)
    return output


def render_zenith_rank(source: Path, rank: int, output: Path) -> Path:
    """Render one authored detachable prong per Zenith rank."""
    if rank < 1:
        raise ValueError("rank must be at least 1")

    with Image.open(source) as opened:
        image = opened.convert("RGB")
    width, height = image.size
    marker, background, erase_bottom = extract_zenith_prong(source)

    # Remove the baked Zenith-I marker; the crown and core badge begin below this
    # intentionally reserved band.
    image.paste(background, (0, 0, width, erase_bottom))

    count = rank
    max_span = width * 0.50
    gap_ratio = 0.36
    max_marker_width = max_span / (count + gap_ratio * max(0, count - 1))
    scale = min(1.0, max_marker_width / marker.width)
    marker_width = max(1, round(marker.width * scale))
    marker_height = max(1, round(marker.height * scale))
    if marker.size != (marker_width, marker_height):
        marker = marker.resize((marker_width, marker_height), Image.Resampling.LANCZOS)

    gap = round(marker_width * gap_ratio)
    total_width = marker_width * count + gap * max(0, count - 1)
    start_x = round((width - total_width) / 2)
    y = max(0, erase_bottom - marker_height)
    for index in range(count):
        x = start_x + index * (marker_width + gap)
        image.paste(marker, (x, y), marker)

    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, format="PNG", optimize=True)
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--levels", type=parse_levels, default=parse_levels("1-5"))
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--prong-out", type=Path)
    args = parser.parse_args()

    if args.prong_out:
        print(save_zenith_prong(args.source, args.prong_out))
    for level in args.levels:
        path = render_zenith_rank(
            args.source,
            level,
            args.out_dir / f"Form_zenith_{level}.png",
        )
        print(path)


if __name__ == "__main__":
    main()
