#!/usr/bin/env python3
"""Mechanical release checks for the shipped Sett art catalog."""

from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageStat


ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "Sett" / "Assets.xcassets"
BG = (10, 13, 18)
BADGE_SIZE = (512, 512)
PORTRAIT_SIZE = (512, 512)
REALM_SIZE = (1206, 2622)
MAX_CATALOG_BYTES = 250 * 1024 * 1024

LEGENDARY_BADGES = {
    "singularity_witness", "atlas_month", "unbroken_year", "called_shot",
    "rested_edge", "bottomless", "phoenix", "six_crowns", "ember_dynasty",
    "keystone", "atlas_age", "kept_year", "clockspire_engine", "deadeye",
    "range_warden", "unified_theory", "perpetual_motion", "master_of_arms",
    "wellspring_eternal", "still_thunder", "greencrown", "master_of_seasons",
    "polaris", "great_circle",
}

NATIVE_SOFT_PIXEL = {
    "CharacterLumaForm2", "CharacterLumaForm3",
    "CharacterNyraForm2", "CharacterNyraForm3",
}

PIXEL_GRID_256 = {
    "CharacterTorrenForm2", "CharacterTorrenForm3", "CharacterTorrenFormFinal",
    "CharacterVegoForm2", "CharacterVegoForm3",
    "CharacterZynForm2", "CharacterZynForm3",
    "CharacterOrin", "CharacterOrinForm2", "CharacterOrinForm3",
    "CharacterOrinFormFinal",
}

REQUIRED_GOLD_PORTRAITS = {
    "CharacterLumaForm2", "CharacterLumaForm3",
    "CharacterNyraForm2", "CharacterNyraForm3",
    "CharacterVegoForm2", "CharacterVegoForm3",
}

TITLE_SAFE_PATRONS = {"barok", "gosi", "nyra", "zyn", "luma", "torren", "orin"}
STAGES = ("threshold", "stirred", "sovereign", "ascended")


def image_path(setdir: Path) -> Path | None:
    contents_path = setdir / "Contents.json"
    if not contents_path.exists():
        return None
    contents = json.loads(contents_path.read_text())
    for entry in contents.get("images", []):
        filename = entry.get("filename")
        if filename and (setdir / filename).exists():
            return setdir / filename
    return None


def adjacent_identity_score(image: Image.Image) -> float:
    pixels = image.convert("RGB").load()
    width, height = image.size
    equal = sum(
        pixels[x, y] == pixels[x - 1, y]
        for y in range(height)
        for x in range(1, width)
    )
    return equal / ((width - 1) * height)


def average_horizontal_run(image: Image.Image) -> float:
    pixels = image.convert("RGB").load()
    width, height = image.size
    runs = 0
    for y in range(height):
        runs += 1
        runs += sum(pixels[x, y] != pixels[x - 1, y] for x in range(1, width))
    return (width * height) / runs


def duplicate_column_fraction(image: Image.Image) -> float:
    rgb = image.convert("RGB")
    columns = [rgb.crop((x, 0, x + 1, rgb.height)).tobytes()
               for x in range(rgb.width)]
    return sum(columns[x] == columns[x - 1]
               for x in range(1, rgb.width)) / (rgb.width - 1)


def art_gold_pixels(image: Image.Image) -> int:
    return sum(
        red > 145 and 75 < green < 230 and blue < 120 and red > green * 1.04
        for red, green, blue in image.convert("RGB").getdata()
    )


def is_badge_gold(color: tuple[int, int, int]) -> bool:
    red, green, blue = color
    return red > 105 and green > 55 and red > blue + 38 and red > green * 1.02


def mask_runs(values: list[bool], min_length: int = 2,
              max_gap: int = 0) -> list[tuple[int, int]]:
    """Return inclusive true-runs, optionally joining tiny antialiasing gaps."""
    raw: list[tuple[int, int]] = []
    start: int | None = None
    for index, value in enumerate([*values, False]):
        if value and start is None:
            start = index
        elif not value and start is not None:
            raw.append((start, index - 1))
            start = None

    merged: list[tuple[int, int]] = []
    for start, end in raw:
        if merged and start - merged[-1][1] - 1 <= max_gap:
            merged[-1] = (merged[-1][0], end)
        else:
            merged.append((start, end))
    return [(start, end) for start, end in merged if end - start + 1 >= min_length]


def component_stats(image: Image.Image, crop: tuple[int, int, int, int],
                    predicate) -> list[dict[str, float]]:
    """Eight-connected component stats for a small, predicate-selected image crop."""
    left, top, right, bottom = crop
    width, height = right - left, bottom - top
    pixels = image.convert("RGB").load()
    mask = bytearray(width * height)
    for local_y, y in enumerate(range(top, bottom)):
        for local_x, x in enumerate(range(left, right)):
            mask[local_y * width + local_x] = predicate(pixels[x, y])

    seen = bytearray(width * height)
    components: list[dict[str, float]] = []
    for local_y in range(height):
        for local_x in range(width):
            origin = local_y * width + local_x
            if not mask[origin] or seen[origin]:
                continue
            stack = [(local_x, local_y)]
            seen[origin] = 1
            area = 0
            min_x = max_x = local_x
            min_y = max_y = local_y
            sum_x = sum_y = 0
            while stack:
                x, y = stack.pop()
                area += 1
                min_x, max_x = min(min_x, x), max(max_x, x)
                min_y, max_y = min(min_y, y), max(max_y, y)
                sum_x += x
                sum_y += y
                for delta_x, delta_y in (
                    (-1, -1), (0, -1), (1, -1),
                    (-1, 0),             (1, 0),
                    (-1, 1),  (0, 1),   (1, 1),
                ):
                    next_x, next_y = x + delta_x, y + delta_y
                    if not (0 <= next_x < width and 0 <= next_y < height):
                        continue
                    index = next_y * width + next_x
                    if mask[index] and not seen[index]:
                        seen[index] = 1
                        stack.append((next_x, next_y))
            components.append({
                "area": area,
                "min_x": min_x + left,
                "max_x": max_x + left,
                "min_y": min_y + top,
                "max_y": max_y + top,
                "center_x": (sum_x / area) + left,
                "center_y": (sum_y / area) + top,
            })
    return components


def flat_edge_rows(image: Image.Image, from_top: bool) -> int:
    rows = range(image.height) if from_top else range(image.height - 1, -1, -1)
    count = 0
    for y in rows:
        extrema = image.crop((0, y, image.width, y + 1)).getextrema()
        if all(
            high - low <= 2 and abs(((low + high) / 2) - BG[index]) <= 2
            for index, (low, high) in enumerate(extrema)
        ):
            count += 1
        else:
            break
    return count


def border_is_exact(image: Image.Image) -> bool:
    pixels = image.convert("RGB").load()
    width, height = image.size
    return (
        all(pixels[x, 0] == BG and pixels[x, height - 1] == BG for x in range(width))
        and all(pixels[0, y] == BG and pixels[width - 1, y] == BG for y in range(height))
    )


def main() -> int:
    failures: list[str] = []
    counts = {"badge": 0, "character": 0, "realm": 0}
    title_luma: dict[tuple[str, str], float] = {}
    realm_luma: dict[tuple[str, str], float] = {}

    for setdir in sorted(CATALOG.glob("*.imageset")):
        name = setdir.stem
        path = image_path(setdir)
        if path is None:
            continue

        if name.startswith("Badge_"):
            kind, expected = "badge", BADGE_SIZE
        elif name.startswith("Character"):
            kind, expected = "character", PORTRAIT_SIZE
        elif name.startswith("Realm_"):
            kind, expected = "realm", REALM_SIZE
        else:
            continue
        counts[kind] += 1

        with Image.open(path) as opened:
            image = opened.convert("RGB")
        if image.size != expected:
            failures.append(f"{name}: {image.size} != {expected}")
            continue
        if opened.mode != "RGB":
            failures.append(f"{name}: mode {opened.mode}, expected RGB")

        if kind in {"badge", "character"} and not border_is_exact(image):
            failures.append(f"{name}: boundary is not exact #0A0D12")

        if kind == "realm":
            top = flat_edge_rows(image, from_top=True)
            bottom = flat_edge_rows(image, from_top=False)
            if max(top, bottom) > image.height * 0.01:
                failures.append(f"{name}: letterbox rows top={top}, bottom={bottom}")

            parts = name.removeprefix("Realm_").rsplit("_", 1)
            if len(parts) == 2 and parts[0] in TITLE_SAFE_PATRONS and parts[1] in STAGES:
                patron, stage = parts
                upper_left = image.convert("L").crop(
                    (0, 0, int(image.width * 0.34), int(image.height * 0.33))
                )
                mean = ImageStat.Stat(upper_left).mean[0]
                title_luma[(patron, stage)] = mean
                realm_luma[(patron, stage)] = ImageStat.Stat(image.convert("L")).mean[0]
                if mean > 60:
                    failures.append(f"{name}: upper-left mean luma {mean:.1f} > 60")

        if name in NATIVE_SOFT_PIXEL:
            duplicate_columns = duplicate_column_fraction(image)
            color_count = len(image.getcolors(maxcolors=image.width * image.height))
            if duplicate_columns > 0.40:
                failures.append(
                    f"{name}: duplicate-column fraction {duplicate_columns:.3f} > 0.40"
                )
            if color_count <= 256:
                failures.append(f"{name}: only {color_count} colors; expected native soft shading")
        elif name in PIXEL_GRID_256:
            run = average_horizontal_run(image)
            if run < 1.8:
                failures.append(f"{name}: average horizontal run {run:.2f}px < 1.8px")

        if name in REQUIRED_GOLD_PORTRAITS:
            gold = art_gold_pixels(image)
            if gold < 50:
                failures.append(f"{name}: only {gold} art-gold pixels")

        if name == "CharacterVegoFormFinal":
            center = image.crop((164, 51, 348, 384))
            dark_figure = sum(
                (red, green, blue) != BG
                and 0.2126 * red + 0.7152 * green + 0.0722 * blue < 55
                for red, green, blue in center.getdata()
            )
            if dark_figure < 8_000:
                failures.append(
                    f"{name}: center has only {dark_figure} dark figure pixels; "
                    "the throne may be empty"
                )

        if name == "Badge_chamber_resident":
            components = component_stats(image, (0, 45, image.width, 300), is_badge_gold)
            arch_stones = [component for component in components if component["area"] >= 3_000]
            left_stones = [stone for stone in arch_stones if stone["center_x"] < 220]
            crown_stones = [stone for stone in arch_stones if 220 <= stone["center_x"] <= 292]
            right_stones = [stone for stone in arch_stones if stone["center_x"] > 292]
            if (len(arch_stones), len(left_stones), len(crown_stones), len(right_stones)) != (
                7, 3, 1, 3
            ):
                failures.append(
                    f"{name}: arch components total/left/crown/right = "
                    f"{len(arch_stones)}/{len(left_stones)}/{len(crown_stones)}/"
                    f"{len(right_stones)}, expected 7/3/1/3"
                )

        if name == "Badge_bottomless":
            center_candidates = []
            for y in range(150, 362):
                for x in range(150, 362):
                    red, green, blue = image.getpixel((x, y))
                    if blue > 160 and green > 110 and blue > red * 1.5:
                        center_candidates.append((x, y))
            if not center_candidates:
                failures.append(f"{name}: no cyan center mote")
            else:
                center_x = round(sum(x for x, _ in center_candidates) / len(center_candidates))
                center_y = round(sum(y for _, y in center_candidates) / len(center_candidates))
                right_ray = [
                    is_badge_gold(image.getpixel((x, center_y)))
                    for x in range(center_x + 1, image.width)
                ]
                radial_runs = mask_runs(right_ray, min_length=2, max_gap=1)
                outer_split = image.width * 0.386
                inner_courses = [
                    run for run in radial_runs
                    if ((run[0] + run[1]) / 2) + 1 < outer_split
                ]
                has_outer_rim = any(
                    ((run[0] + run[1]) / 2) + 1 >= outer_split
                    for run in radial_runs
                )
                course_count = len(inner_courses) + int(has_outer_rim)
                if course_count != 7 or len(inner_courses) != 6:
                    failures.append(
                        f"{name}: right radial scan finds {len(inner_courses)} thin courses "
                        f"+ {int(has_outer_rim)} outer rim = {course_count}, expected 6 + 1 = 7"
                    )

        if name == "Badge_in_the_zone":
            row_profile = []
            for y in range(275, 505):
                gold = sum(
                    is_badge_gold(image.getpixel((x, y)))
                    for x in range(100, 412)
                )
                row_profile.append(gold / 312 >= 0.65)
            courses = mask_runs(row_profile, min_length=10, max_gap=1)
            heights = [end - start + 1 for start, end in courses]
            if len(courses) != 8 or min(heights, default=0) < 18 or (
                heights and max(heights) - min(heights) > 8
            ):
                failures.append(
                    f"{name}: course bands/heights = {len(courses)}/{heights}, "
                    "expected 8 equal full-height courses"
                )
            else:
                joint_counts = []
                for start, end in courses:
                    y = 275 + ((start + end) // 2)
                    row_runs = mask_runs([
                        is_badge_gold(image.getpixel((x, y)))
                        for x in range(100, 412)
                    ], min_length=4)
                    joint_counts.append(len(row_runs))
                if any(count < 3 for count in joint_counts):
                    failures.append(
                        f"{name}: per-course brick-run counts {joint_counts}; "
                        "every course needs visible vertical joints"
                    )

        if name == "CharacterOrin":
            compass_crop = (180, 220, 333, 386)
            compass_gold = outside_gold = saturated_blue = 0
            for y in range(image.height):
                for x in range(image.width):
                    red, green, blue = image.getpixel((x, y))
                    is_gold = (
                        red > 145 and 75 < green < 230 and blue < 120
                        and red > green * 1.04
                    )
                    if is_gold:
                        if (compass_crop[0] <= x < compass_crop[2]
                                and compass_crop[1] <= y < compass_crop[3]):
                            compass_gold += 1
                        else:
                            outside_gold += 1
                    saturated_blue += (
                        blue > 70 and blue > red * 1.4 and blue > green * 1.05
                        and max(red, green, blue) - min(red, green, blue) > 35
                    )
            if compass_gold < 2_000 or outside_gold > 50:
                failures.append(
                    f"{name}: compass/outside art-gold pixels = "
                    f"{compass_gold}/{outside_gold}, expected >=2000/<=50"
                )
            blue_fraction = saturated_blue / (image.width * image.height)
            if blue_fraction > 0.06:
                failures.append(
                    f"{name}: saturated-blue fraction {blue_fraction:.3f} > 0.060; "
                    "cloak should read near-black"
                )

            cyan_components = component_stats(
                image, (0, 90, image.width, 230),
                lambda color: (
                    color[2] > 100 and color[1] > 70
                    and color[2] > color[0] * 1.4
                    and color[1] > color[0] * 1.4
                ),
            )
            motes = [
                component for component in cyan_components
                if component["area"] >= 8
                and (component["max_x"] < 120 or component["min_x"] > 392)
            ]
            if len(motes) != 6 or any(component["area"] > 50 for component in motes):
                failures.append(
                    f"{name}: lateral cyan backdrop components = "
                    f"{[(int(c['area']), int(c['min_x']), int(c['min_y'])) for c in motes]}, "
                    "expected exactly six tiny motes and no large wisps"
                )

        if kind == "badge" and name.removeprefix("Badge_") in LEGENDARY_BADGES:
            lavender = sum(
                blue > red + 20 and red > green + 8 and blue > 150
                for red, green, blue in image.getdata()
            )
            if lavender < 50:
                failures.append(f"{name}: only {lavender} cool-lavender cue pixels")

    zyn = [realm_luma.get(("zyn", stage)) for stage in STAGES[:3]]
    if all(value is not None for value in zyn) and not (zyn[0] < zyn[1] < zyn[2]):
        failures.append(
            "Realm_zyn progression is inverted: "
            + " < ".join(f"{value:.1f}" for value in zyn)
        )

    catalog_bytes = sum(path.stat().st_size for path in CATALOG.rglob("*.*") if path.is_file())
    if catalog_bytes > MAX_CATALOG_BYTES:
        failures.append(
            f"asset catalog is {catalog_bytes / 1024 / 1024:.1f} MiB "
            f"> {MAX_CATALOG_BYTES / 1024 / 1024:.0f} MiB"
        )

    print(
        f"audited {counts['badge']} badges, {counts['character']} portraits, "
        f"{counts['realm']} realms; catalog {catalog_bytes / 1024 / 1024:.1f} MiB"
    )
    if failures:
        print(f"FAIL ({len(failures)}):")
        print("\n".join(f"- {failure}" for failure in failures))
        return 1
    print(
        "PASS: dimensions, RGB mattes, realm bleed/title lock, portrait media/gold, "
        "pixel grids, rarity cues, Pass 4 counts, and Orin palette/aura"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
