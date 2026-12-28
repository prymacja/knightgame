"""Reproduce the alternate rat pigments without touching any geometry.

The original raster's physical material values distinguish the fur, rump,
belly and muzzle. The exact baked upper-left light and dithering are retained
as per-material shade; only the coat's albedo is changed. Bare flesh, tail,
eyes, teeth and whiskers retain the original registered pixels.
Run after bake.py with Python + Pillow + NumPy.
"""
from pathlib import Path
import sys
from shutil import copyfile
from PIL import Image
import numpy as np

ART = Path(__file__).resolve().parents[2] / "abbey4" / "art"
BASE = ART / "giant_rat_turn"
original = np.asarray(Image.open(str(BASE) + ".png").convert("RGBA"))
spec = np.asarray(Image.open(str(BASE) + "_spec.png").convert("RGBA"))
# Canonical material IDs (matching bake.py) and albedo.
materials = {
    "fur": ((5,47,10), (101,85,69)),
    "back": ((6,50,10), (82,75,66)),
    "belly": ((5,43,9), (137,118,92)),
    "muzzle": ((8,56,11), (121,99,81)),
}
coats = {
    "grey":  [(75,74,67), (62,61,57), (115,110,97), (89,83,74)],
    "black": [(40,39,35), (32,31,28), (76,72,65), (55,50,45)],
    "white": [(164,157,137), (145,141,127), (176,168,146), (160,149,130)],
}
fall_only = "--fall-only" in sys.argv
for variant, ramps in coats.items():
    out = original.copy()
    for (response, source), target in zip(materials.values(), ramps):
        mask = (spec[:,:,:3] == response).all(axis=2) & (spec[:,:,3] > 0)
        # Reconstruct the quantized lighting factor from pigment against
        # its base albedo. Mean ratios minimize native-channel error.
        shade = np.mean(original[mask,:3].astype(float) / source, axis=1)
        out[mask,:3] = np.clip(np.round(shade[:,None] * target / 7) * 7, 8, 232).astype(np.uint8)
    dest = ART / f"giant_rat_{variant}_turn"
    if fall_only:
        for ext, page in ((".png",out),("_spec.png",spec),("_palette.png",np.asarray(Image.open(str(BASE)+"_palette.png").convert("RGBA")))):
            old=np.array(Image.open(str(dest)+ext).convert("RGBA"))
            for j in range(30*8,38*8):
                x,y=j%16*64,j//16*64
                old[y:y+64,x:x+64]=page[y:y+64,x:x+64]
            Image.fromarray(old).save(str(dest)+ext,optimize=True)
        continue
    Image.fromarray(out).save(str(dest)+".png", optimize=True)
    for ext in ("_spec.png", "_palette.png", ".tres"):
        copyfile(str(BASE)+ext, str(dest)+ext)
    assert np.array_equal(out[:,:,3],original[:,:,3])
