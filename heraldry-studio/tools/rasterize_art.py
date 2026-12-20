"""Rasterize heraldic artwork to tightly fitted, recolorable PNGs.

Install the packages in requirements-raster.txt, then run
python tools/rasterize_art.py source.svg destination.png [--id artwork-id].
The indexed palette lets the studio recolor neutral artwork in the browser.
"""
import argparse
import io
import re
from pathlib import Path

import resvg_py
from PIL import Image, ImageOps


def repair_moor(svg):
    """Replace the previous flat, untied band with a band and tied ends."""
    svg = re.sub(r'<path d="M 91,145 Q 164,120 280,165[^>]+/>', '', svg)
    svg = svg.replace('viewBox="37.340446 61.375 250.56 304.2825"',
                      'viewBox="37.340446 61.375 282 304.2825"')
    svg = svg.replace('width="250.56" height="304.2825"',
                      'width="282" height="304.2825"')
    band = '''<g fill="#ff00ff" stroke="#101010" stroke-width="1.6" stroke-linejoin="round">
      <path d="M274 163 Q290 156 298 170 Q304 179 315 182 L307 188 Q297 186 290 179 L279 170Z"/>
      <path d="M280 165 Q295 173 293 187 Q292 196 303 209 L294 208 L289 214 Q280 201 282 190 Q284 178 275 172Z"/>
      <path d="M92 145 C130 130 183 126 222 139 C245 146 264 155 277 165 L273 173 C242 157 223 149 199 145 C160 138 127 141 88 155Z"/>
      <path d="M271 163 Q278 157 285 165 L286 173 Q279 179 272 173Z"/>
      <path d="M275 164 Q279 169 274 173 M285 166 280 173" fill="none" stroke-width="1"/>
    </g>'''
    return svg.replace('</svg>', band + '</svg>')


def rasterize_svg(svg, ident='', size=1536):
    if ident == 'coverage-moors-head-couped-1':
        svg = repair_moor(svg)
    # First render larger than the deliverable to smooth edges on downsampling.
    rendered = resvg_py.svg_to_bytes(svg_string=svg, zoom=3)
    image = Image.open(io.BytesIO(rendered)).convert('RGBA')
    # Render dimensions vary by source. Re-render small originals at high resolution.
    if max(image.size) < size:
        image = Image.open(io.BytesIO(resvg_py.svg_to_bytes(
            svg_string=svg, zoom=3 * size / max(image.size)))).convert('RGBA')
    bounds = image.getchannel('A').point(lambda a: 255 if a >= 12 else 0).getbbox()
    if not bounds:
        raise ValueError(f'Empty artwork: {ident}')
    image = image.crop(bounds)
    padding = max(8, round(size * .01))
    scale = (size - 2 * padding) / max(image.size)
    image = image.resize(tuple(max(1, round(n * scale)) for n in image.size),
                         Image.Resampling.LANCZOS)
    image = ImageOps.expand(image, padding, fill=(0, 0, 0, 0))
    indexed = image.quantize(colors=256, method=Image.Quantize.FASTOCTREE,
                             dither=Image.Dither.NONE)
    if ident == 'coverage-moors-head-couped-1':
        # Reserve a distinct color while quantizing so the ivory band cannot
        # collapse into the recolorable face palette. Convert it back to ivory.
        palette = indexed.getpalette('RGBA')
        for i in range(0, len(palette), 4):
            r, g, b = palette[i:i+3]
            if r > g + 8 and b > g + 8:
                shade = max(r, b) / 255
                palette[i:i+3] = [round(v * shade) for v in (248, 242, 228)]
        indexed.putpalette(palette, rawmode='RGBA')
    output = io.BytesIO()
    indexed.save(output, format='PNG', optimize=True)
    return output.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    parser.add_argument('--id', default='')
    args = parser.parse_args()
    args.destination.write_bytes(rasterize_svg(args.source.read_text(encoding='utf-8'), args.id))


if __name__ == '__main__':
    main()
