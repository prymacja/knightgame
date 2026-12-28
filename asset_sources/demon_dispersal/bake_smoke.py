"""Small reusable native smoke stamp bank for Godot's C++ alpha blitter.

Every cell is drawn at the same native world-pixel pitch, not scaled or
filtered in game. Shape, size, fringe grain, density and shade vary; alpha
steps share the identical shape and shade so fading cannot flicker.
"""
from pathlib import Path
import math
import random

from PIL import Image

RADII = (2, 3.5, 5, 6.5, 8, 10, 12, 14, 17)
FORMS = (.83, 1., 1.24, 1.1)
LEVELS = 15
CELL = (48, 36)
COLUMNS = 18
PALETTE = ((22, 20, 24), (48, 44, 46), (75, 70, 72))
root = Path(__file__).resolve().parents[2]
count = len(RADII) * len(FORMS) * LEVELS
atlas = Image.new("RGBA", (COLUMNS * CELL[0], math.ceil(count / COLUMNS) * CELL[1]))
for form_id, form in enumerate(FORMS):
    for radius_id, radius in enumerate(RADII):
        rng = random.Random((form_id + 4) * 991 + radius_id * 1237)
        phase = form_id * 1.41 + radius_id * .187
        profile = []
        for y in range(CELL[1]):
            for x in range(CELL[0]):
                vx = (x - CELL[0] // 2) / (radius * form)
                vy = (y - CELL[1] // 2) / (radius * .72)
                grain = rng.random()
                edge = math.hypot(vx, vy) + .095 * math.sin(math.atan2(vy, vx) * 5 + phase) + .13 * grain
                if edge > 1.08 or edge > .84 and grain > .58:
                    continue
                density = .86 if edge < .46 else .62 if edge < .77 else .31
                rgb = PALETTE[0 if grain < .56 else 1 if grain < .91 else 2]
                profile.append((x, y, density, rgb))
        for level in range(1, LEVELS + 1):
            index = (form_id * len(RADII) + radius_id) * LEVELS + level - 1
            base_x, base_y = (index % COLUMNS) * CELL[0], (index // COLUMNS) * CELL[1]
            for x, y, density, rgb in profile:
                atlas.putpixel((base_x + x, base_y + y), (*rgb, round(255 * density * level / LEVELS)))
atlas.save(root / "abbey4" / "art" / "demon_smoke.png", optimize=True)
