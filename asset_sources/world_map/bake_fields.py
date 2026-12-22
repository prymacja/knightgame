"""Compile editable V4 geometry into numeric shader inputs, never composited art."""
import json
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from render_region import ROOT, read, signed, path_distance, noise, weight


def bake():
    spec = json.loads((ROOT / "map.json").read_text())
    w, h = spec["native_size"]
    y, x = np.indices((h, w))
    seed = spec["seed"]
    out = ROOT / "fields"
    out.mkdir(exist_ok=True)

    def save(name, *channels):
        data = np.stack(channels, axis=-1).clip(0, 1)
        Image.fromarray(np.rint(data * 255).astype("uint8")).save(out / (name + ".png"))

    terrain = read("terrain_ids_raw")
    warp = (noise(x, y, 23, seed+110)-.5)*5 + (noise(x, y, 8, seed+111)-.5)*2
    biome = np.stack([weight(signed(terrain == i)+warp, 5, x, y) for i in range(1, 5)])
    biome /= np.maximum(biome.sum(axis=0), 1e-6)
    save("biome", *biome[:3])  # wheat is the remainder

    town = spec["town"]
    mask = Image.new("L", (w, h))
    ImageDraw.Draw(mask).polygon(list(map(tuple, town["wall_polygon"])), fill=255)
    inside = np.asarray(mask) > 127
    cx, cy = town["center"]
    plaza = weight(20-np.hypot(x-cx, y-cy)+warp*.45, 2, x, y)
    clearing = np.zeros_like(warp)
    for village in spec["villages"]:
        cx, cy = village["center"]
        if terrain[cy, cx] in (1, 2):
            clearing = np.maximum(clearing, weight(39-np.hypot(x-cx, y-cy)+warp, 7, x, y))
    save("settlement", inside, plaza, clearing)

    roads = []
    verge = np.zeros_like(warp)
    jitter = (noise(x, y, 25, seed+50)-.5)*2.5
    for material in ("dirt_path", "cobble_road"):
        d = np.full((h, w), -100., dtype=np.float32)
        for route in spec["paths"]:
            if route["material"] == material:
                np.maximum(d, route["width"]/2-path_distance(route, w, h), out=d)
        d += jitter
        verge = np.maximum(verge, weight(d+2, 2.1, x, y))
        roads.append(weight(d, 1.4, x, y))
    save("roads", *roads, verge)

    minor, major, lake = [read(k) > 0 for k in ("minor_river", "major_river", "lake")]
    territory = read("territory") > 127
    lake_distance = signed(lake | ~territory)
    water = np.maximum.reduce([signed(minor)-.05, signed(major)+.75, lake_distance])
    water += (noise(x, y, 13, seed+83)-.5)*.8
    save("shore", (water+4)/8, weight(lake_distance+1, 2, x, y), weight(water+1.6, 1.5, x, y))
    save("navigation", territory, minor | ndi.binary_dilation(major) | lake, lake)


if __name__ == "__main__":
    bake()
