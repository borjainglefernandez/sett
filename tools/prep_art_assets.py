#!/usr/bin/env python3
"""Package generated exercise art into the Xcode asset catalog.

Sources must be square. They are flattened directly onto the required navy background,
resized edge-to-edge to 1254x1254, and written without padding or an inset matte. Badge
and form keys keep their catalog names; exercise, muscle, and forge keys use ExArt_.
"""
import json, os, sys
from PIL import Image

ART = os.environ.get("ART_SRC") or sys.exit("set ART_SRC to the generated-art directory")
CATALOG = os.environ.get("ART_CATALOG", "/Users/borja/Projects/sett-v2/Sett/Assets.xcassets")
BG = (10, 13, 18)  # #0A0D12 — required full-bleed background
TARGET_SIZE = (1254, 1254)
LANCZOS = getattr(Image, "Resampling", Image).LANCZOS


def asset_name(key):
    if key.startswith(("Badge_", "Form_")):
        return key
    return f"ExArt_{key}"


count = 0
for fname in sorted(os.listdir(ART)):
    if not fname.endswith(".png"):
        continue
    key = fname[:-4]
    source_path = os.path.join(ART, fname)
    with Image.open(source_path) as source:
        if source.width != source.height:
            sys.exit(
                f"{fname}: expected a square 1:1 source, got {source.width}x{source.height}"
            )

        # Preserve every source pixel to the edge. Flattening transparency at the same
        # dimensions guarantees the required solid navy without introducing a matte.
        rgba = source.convert("RGBA")
        background = Image.new("RGBA", rgba.size, BG + (255,))
        img = Image.alpha_composite(background, rgba).convert("RGB")
        if img.size != TARGET_SIZE:
            img = img.resize(TARGET_SIZE, LANCZOS)

    setdir = os.path.join(CATALOG, f"{asset_name(key)}.imageset")
    os.makedirs(setdir, exist_ok=True)
    img.save(os.path.join(setdir, "art.png"), format="PNG", optimize=True)
    with open(os.path.join(setdir, "Contents.json"), "w") as contents:
        json.dump({"images": [{"filename": "art.png", "idiom": "universal"}],
                   "info": {"author": "xcode", "version": 1}},
                  contents, indent=2)
    count += 1
print(f"packaged {count} imagesets into {CATALOG}")
