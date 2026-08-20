#!/usr/bin/env python3
"""Package generated art into the Xcode asset catalog.

This is the last, deterministic quality gate for the generated-art run:

* badges and portraits become 512x512 RGB on the exact #0A0D12 app field;
* hard-grid portrait ladders are forced onto a real nearest-neighbour pixel grid;
* Luma and Nyra mid-forms stay native 512px soft pixel art instead of being
  crushed into a coarse 128px upscale;
* realms must already use the app's native 1206:2622 aspect (no crop or letterbox);
* legendary sigils receive one restrained cool prismatic perimeter cue.

Badge, form, realm, and character keys keep their catalog names; exercise, muscle, and
forge keys use ExArt_.
"""
import json, os, sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageChops, ImageFilter

ART = os.environ.get("ART_SRC") or sys.exit("set ART_SRC to the generated-art directory")
CATALOG = os.environ.get("ART_CATALOG", "/Users/borja/Projects/sett-v2/Sett/Assets.xcassets")
BG = (10, 13, 18)  # #0A0D12 — required full-bleed background
TARGET_SIZE = (1254, 1254)
BADGE_SIZE = (512, 512)
PORTRAIT_SIZE = (512, 512)
REALM_SIZE = (1206, 2622)
CHAMBER_SIZE = (768, 1344)
LANCZOS = getattr(Image, "Resampling", Image).LANCZOS
NEAREST = getattr(Image, "Resampling", Image).NEAREST
QUANTIZE = getattr(Image, "Quantize", Image).MEDIANCUT
NO_DITHER = getattr(Image, "Dither", Image).NONE
LEGENDARY_BADGES = {
    # Live progression_config legendaries plus every legendary in ART-RUN-2026-07.
    "Badge_singularity_witness", "Badge_atlas_month", "Badge_unbroken_year",
    "Badge_called_shot", "Badge_rested_edge", "Badge_bottomless", "Badge_phoenix",
    "Badge_six_crowns", "Badge_ember_dynasty", "Badge_keystone", "Badge_atlas_age",
    "Badge_kept_year", "Badge_clockspire_engine", "Badge_deadeye",
    "Badge_range_warden", "Badge_unified_theory", "Badge_perpetual_motion",
    "Badge_master_of_arms", "Badge_wellspring_eternal", "Badge_still_thunder",
    "Badge_greencrown", "Badge_master_of_seasons", "Badge_polaris",
    "Badge_great_circle",
}

# Pass 3 established that these Form-I anchors are finely shaded, native-resolution
# pixel art. A forced 128px round-trip created the visible 4x grid that the re-audit
# rejected, so these siblings must retain native 512px detail and light AA.
NATIVE_SOFT_PIXEL = {
    "CharacterLumaForm2", "CharacterLumaForm3",
    "CharacterNyraForm2", "CharacterNyraForm3",
}

# These groups are intentionally authored on a hard 256px grid. A NEAREST
# round-trip removes 1px airbrushed noise while preserving their silhouettes.
PIXEL_GRID_256 = {
    "CharacterTorrenForm2", "CharacterTorrenForm3", "CharacterTorrenFormFinal",
    "CharacterVegoForm2", "CharacterVegoForm3",
    "CharacterZynForm2", "CharacterZynForm3",
    "CharacterOrin", "CharacterOrinForm2", "CharacterOrinForm3",
    "CharacterOrinFormFinal",
}

PRESERVE_GOLD_AFTER_PIXEL_LOCK = {
    "CharacterVegoForm2", "CharacterVegoForm3",
}


def asset_name(key):
    if key.startswith(("Badge_", "Form_", "Realm_", "Character", "Chamber")):
        return key
    return f"ExArt_{key}"


count = 0


def luminance(rgb):
    return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]


def add_prismatic_edge(img):
    """Add a restrained cool cyan-to-lavender perimeter cue to legendary sigils."""
    background = Image.new("RGB", img.size, BG)
    subject = ImageChops.difference(img, background).convert("L")
    subject = subject.point(lambda value: 255 if value > 18 else 0)
    inner = subject.filter(ImageFilter.MinFilter(3))
    edge = ImageChops.subtract(subject, inner)
    prism = Image.new("RGB", img.size)
    pixels = prism.load()
    width, height = img.size
    # No warm spectrum stop: "prismatic" must never become a ROYGBIV rainbow.
    palette = ((127, 227, 255), (174, 214, 255), (203, 178, 255), (239, 244, 255))
    for y in range(height):
        for x in range(width):
            pixels[x, y] = palette[((x * 3) + (y * 2)) % len(palette)]
    edge = edge.point(lambda value: min(175, value))
    return Image.composite(prism, img, edge)


def normalize_dark_background(img):
    """Replace only border-connected near-black matte with the exact app navy."""
    img = img.convert("RGB")
    width, height = img.size
    pixels = img.load()
    corners = [pixels[0, 0], pixels[width - 1, 0], pixels[0, height - 1],
               pixels[width - 1, height - 1]]
    corners = sorted(corners, key=luminance)
    key = tuple(sorted(channel[i] for channel in corners)[len(corners) // 2]
                for i in range(3))
    if sum(luminance(corner) > 40 for corner in corners) >= 3:
        raise ValueError("opaque light/checkerboard portrait background")

    def is_matte(color):
        return luminance(color) < 36 and max(abs(color[i] - key[i]) for i in range(3)) <= 18

    queue = deque()
    seen = bytearray(width * height)
    for x in range(width):
        queue.append((x, 0)); queue.append((x, height - 1))
    for y in range(height):
        queue.append((0, y)); queue.append((width - 1, y))
    while queue:
        x, y = queue.popleft()
        index = y * width + x
        if seen[index]:
            continue
        seen[index] = 1
        if not is_matte(pixels[x, y]):
            continue
        pixels[x, y] = BG
        if x: queue.append((x - 1, y))
        if x + 1 < width: queue.append((x + 1, y))
        if y: queue.append((x, y - 1))
        if y + 1 < height: queue.append((x, y + 1))

    # The catalog contract is full-bleed exact navy at the canvas boundary.
    for x in range(width):
        pixels[x, 0] = BG; pixels[x, height - 1] = BG
    for y in range(height):
        pixels[0, y] = BG; pixels[width - 1, y] = BG
    return img


def adjacent_identity_score(img):
    pixels = img.convert("RGB").load()
    width, height = img.size
    equal = sum(pixels[x, y] == pixels[x - 1, y]
                for y in range(height) for x in range(1, width))
    return equal / ((width - 1) * height)


def average_horizontal_run(img):
    pixels = img.convert("RGB").load()
    width, height = img.size
    runs = 0
    for y in range(height):
        runs += 1
        for x in range(1, width):
            runs += pixels[x, y] != pixels[x - 1, y]
    return (width * height) / runs


def duplicate_column_fraction(img):
    """Detect a hard 2x/4x nearest-neighbour upscale at the whole-column level."""
    rgb = img.convert("RGB")
    columns = [rgb.crop((x, 0, x + 1, rgb.height)).tobytes()
               for x in range(rgb.width)]
    return sum(columns[x] == columns[x - 1]
               for x in range(1, rgb.width)) / (rgb.width - 1)


def pixel_lock(img, grid_size, colors):
    locked = img.resize((grid_size, grid_size), NEAREST)
    locked = locked.quantize(colors=colors, method=QUANTIZE, dither=NO_DITHER).convert("RGB")
    return locked.resize(PORTRAIT_SIZE, NEAREST)


def restore_art_gold(locked, source):
    """Keep sparse authored gold from disappearing during adaptive quantization."""
    source = source.convert("RGB")
    mask = Image.new("L", source.size)
    mask.putdata([
        255 if red > 145 and 75 < green < 230 and blue < 120 and red > green * 1.04 else 0
        for red, green, blue in source.getdata()
    ])
    mask = mask.filter(ImageFilter.MaxFilter(3))
    gold = Image.new("RGB", source.size, (245, 166, 35))
    return Image.composite(gold, locked, mask)


def flat_edge_rows(img, from_top=True):
    """Count exact/near-exact #0A0D12 matte rows at one realm edge."""
    rows = range(img.height) if from_top else range(img.height - 1, -1, -1)
    count = 0
    for y in rows:
        extrema = img.crop((0, y, img.width, y + 1)).getextrema()
        if all(high - low <= 2 and abs(((low + high) / 2) - BG[i]) <= 2
               for i, (low, high) in enumerate(extrema)):
            count += 1
        else:
            break
    return count


def normalize_catalog_square_mattes():
    """Give every shipped badge, player form, and portrait one RGB matte contract."""
    setdirs = {
        *Path(CATALOG).glob("Badge_*.imageset"),
        *Path(CATALOG).glob("Form_*.imageset"),
        *Path(CATALOG).glob("Character*.imageset"),
    }
    for setdir in sorted(setdirs):
        contents_path = setdir / "Contents.json"
        if not contents_path.exists():
            continue
        contents = json.loads(contents_path.read_text())
        filenames = [entry.get("filename") for entry in contents.get("images", [])
                     if entry.get("filename")]
        for filename in filenames:
            path = setdir / filename
            if not path.exists():
                continue
            with Image.open(path) as source:
                rgba = source.convert("RGBA")
                canvas = Image.new("RGBA", rgba.size, BG + (255,))
                square = Image.alpha_composite(canvas, rgba).convert("RGB")
            if setdir.name.startswith("Form_"):
                target_size = TARGET_SIZE
            elif setdir.name.startswith("Badge_"):
                target_size = BADGE_SIZE
            else:
                target_size = PORTRAIT_SIZE
            if square.size != target_size:
                square = square.resize(target_size, LANCZOS)
            try:
                square = normalize_dark_background(square)
            except ValueError as exc:
                sys.exit(f"{path}: {exc}")
            square.save(path, format="PNG", optimize=True)


for fname in sorted(os.listdir(ART)):
    if not fname.endswith(".png"):
        continue
    key = fname[:-4]
    source_path = os.path.join(ART, fname)
    with Image.open(source_path) as source:
        # Preserve every source pixel to the edge. Flattening transparency at the same
        # dimensions guarantees the required solid navy without introducing a matte.
        rgba = source.convert("RGBA")
        alpha_min, alpha_max = rgba.getchannel("A").getextrema()
        if key.startswith("Character") and alpha_min == 255 and alpha_max == 255:
            source_rgb = rgba.convert("RGB")
            corners = [
                source_rgb.getpixel((0, 0)),
                source_rgb.getpixel((source.width - 1, 0)),
                source_rgb.getpixel((0, source.height - 1)),
                source_rgb.getpixel((source.width - 1, source.height - 1)),
            ]
            if sum(luminance(corner) > 40 for corner in corners) >= 3:
                sys.exit(
                    f"{fname}: rejected opaque light portrait background; regenerate on full-bleed #0A0D12"
                )
        background = Image.new("RGBA", rgba.size, BG + (255,))
        img = Image.alpha_composite(background, rgba).convert("RGB")
        if key.startswith("Realm_") or key == "ChamberWhite":
            target_size = CHAMBER_SIZE if key == "ChamberWhite" else REALM_SIZE
            target_ratio = target_size[0] / target_size[1]
            source_ratio = img.width / img.height
            if abs(source_ratio - target_ratio) / target_ratio > 0.015:
                sys.exit(
                    f"{fname}: realm source is {img.width}x{img.height} ({source_ratio:.4f}); "
                    f"generate natively near {target_size[0]}:{target_size[1]} ({target_ratio:.4f}) — no crop/pad allowed"
                )
            top_bar, bottom_bar = flat_edge_rows(img), flat_edge_rows(img, from_top=False)
            if max(top_bar, bottom_bar) > img.height * 0.01:
                sys.exit(f"{fname}: rejected letterbox ({top_bar}px top, {bottom_bar}px bottom)")
            # Native-ratio resize only: every source pixel survives and output stays full bleed.
            img = img.resize(target_size, LANCZOS)
        else:
            if source.width != source.height:
                sys.exit(
                    f"{fname}: expected a square 1:1 source, got {source.width}x{source.height}"
                )
            target_size = (
                PORTRAIT_SIZE if key.startswith("Character")
                else BADGE_SIZE if key.startswith("Badge_")
                else TARGET_SIZE
            )
            if img.size != target_size:
                img = img.resize(target_size, LANCZOS)
            if key.startswith(("Badge_", "Form_", "Character")):
                try:
                    img = normalize_dark_background(img)
                except ValueError as exc:
                    kind = (
                        "portrait" if key.startswith("Character")
                        else "player form" if key.startswith("Form_")
                        else "badge"
                    )
                    sys.exit(
                        f"{fname}: rejected {kind} {exc}; "
                        "regenerate on full-bleed #0A0D12"
                    )
            if key.startswith("Character"):
                if key in NATIVE_SOFT_PIXEL:
                    duplicate_columns = duplicate_column_fraction(img)
                    color_count = len(img.getcolors(maxcolors=img.width * img.height))
                    if duplicate_columns > 0.40:
                        sys.exit(
                            f"{fname}: duplicate-column fraction {duplicate_columns:.3f} > 0.40; "
                            "regenerate as native 512px soft pixel art"
                        )
                    if color_count <= 256:
                        sys.exit(
                            f"{fname}: only {color_count} colors; regenerate with native soft shading"
                        )
                elif key in PIXEL_GRID_256:
                    source_at_target = img
                    img = pixel_lock(source_at_target, 256, 64)
                    if key in PRESERVE_GOLD_AFTER_PIXEL_LOCK:
                        img = restore_art_gold(img, source_at_target)
                    run = average_horizontal_run(img)
                    if run < 1.8:
                        sys.exit(f"{fname}: average run {run:.2f}px < 1.8px")
        if key in LEGENDARY_BADGES:
            img = add_prismatic_edge(img)

    setdir = os.path.join(CATALOG, f"{asset_name(key)}.imageset")
    os.makedirs(setdir, exist_ok=True)
    output_filename = "bg_white.png" if key == "ChamberWhite" else "art.png"
    img.save(os.path.join(setdir, output_filename), format="PNG", optimize=True)
    with open(os.path.join(setdir, "Contents.json"), "w") as contents:
        json.dump({"images": [{"filename": output_filename, "idiom": "universal"}],
                   "info": {"author": "xcode", "version": 1}},
                  contents, indent=2)
    count += 1
normalize_catalog_square_mattes()
print(f"packaged {count} imagesets into {CATALOG}")
