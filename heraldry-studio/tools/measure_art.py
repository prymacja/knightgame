"""Measure the visible mass of each PNG for automatic optical placement.

Run after changing artwork, using the Pillow dependency in requirements-raster.txt.
"""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def main():
    result = {}
    for path in sorted((ROOT / 'assets' / 'art').glob('*.png')):
        with Image.open(path) as source:
            width, height = source.size
            alpha = source.convert('RGBA').getchannel('A')
            alpha.thumbnail((256, 256), Image.Resampling.BOX)
            w, h = alpha.size
            pixels = alpha.load()
            mass = sx = sy = 0
            for y in range(h):
                for x in range(w):
                    a = pixels[x, y]
                    mass += a
                    sx += (x + .5) * a
                    sy += (y + .5) * a
            result[path.stem] = {
                'width': width, 'height': height,
                'centerX': round(sx / mass / w, 4) if mass else .5,
                'centerY': round(sy / mass / h, 4) if mass else .5,
            }
    (ROOT / 'assets' / 'art-placement.json').write_text(
        json.dumps(result, indent=2) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
