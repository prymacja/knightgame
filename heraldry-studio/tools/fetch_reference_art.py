"""Refresh the extra artwork selected from the International Heraldry audit.

The reference site is used for identification. The bundled illustrations come
from the separately credited Traceable Heraldic Art collection.
"""
import json
import re
from pathlib import Path
from fetch_art import ALLOWED_SOURCES, clean_svg, download
from rasterize_art import rasterize_svg

ROOT = Path(__file__).resolve().parents[1]
SELECTION = {
    'Symbol': ['Cross Moline', 'Cross Potent', 'Cross Fourchy', 'Maltese Cross',
               'Cross Pomelly', 'Cross Swallowtailed', 'Cross Of Jerusalem',
               'Cross Of Lorraine', 'Cross Of Santiago', 'Greek Cross',
               'Cross Doubly Pommeled', 'Cross Miller', 'Cross of Four Lozenges',
               'Rustre', 'Roundel Barry Wavy, or Fountain', 'Sun In His Splendor',
               'Hand of Benediction', 'Mullet Pierced', 'Mullet Voided', 'Mascle',
               'Maple Leaf', 'Mullet of 6 Points'],
    'Animal': ['Lion Salient', 'Lion Sejant', 'Lion Sejant Guardant',
               'Lion Statant', 'Lion Courant', 'Lion Queue Forchy',
               'Lion Queue Nowed', 'Lion Regardant', 'Lion Passant Reguardant',
               'Griffin Passant', 'Wyvern', 'Wyvern Erect',
               'Pelican In Its Piety', 'Horse Passant', 'Fish', 'Mermaid',
               "Bull's Head Cabossed", "Wolf's Head Erased", "Wolf's Head Cabossed",
               'Natural Dolphin', 'Lion Sejant Erect', 'Lion Statant Guardant',
               'Lion Guardant'],
    'Object': ['Fasces'],
}


def main():
    entries = json.loads(download('https://heraldicart.org/entries.json'))
    manifest = ROOT / 'assets' / 'charges-reference.json'
    existing = {a['id']: a for a in json.loads(manifest.read_text(encoding='utf-8'))} if manifest.exists() else {}
    records = []
    for category, names in SELECTION.items():
        for name in names:
            matches = [e for e in entries if e.get('name', '').casefold() == name.casefold()
                       and e.get('svgs', {}).get('Charge') and e.get('sources')
                       and set(e['sources']).issubset(ALLOWED_SOURCES)]
            if not matches:
                print('No reviewed source:', name)
                continue
            entry = matches[0]
            ident = 'reference-' + re.sub(r'[^a-z0-9]+', '-', name.lower()).strip('-')
            if ident in existing and (ROOT / 'assets' / 'art' / (ident + '.png')).exists():
                records.append(existing[ident])
                continue
            url = entry['svgs']['Charge']
            svg = clean_svg(download(url))
            (ROOT / 'assets' / 'art' / (ident + '.png')).write_bytes(rasterize_svg(svg, ident))
            version = '3.0' if 'Viking Answer Lady SVG Images For Heralds' in entry['sources'] else '4.0'
            records.append({
                'id': ident, 'name': name, 'category': category,
                'attribution': (entry.get('attribution') or entry['sources'][0]) +
                    ' Rasterized and recolored for Heraldry Studio.',
                'source': url, 'page': entry['href'],
                'license': 'CC BY-SA ' + version,
                'licenseUrl': 'https://creativecommons.org/licenses/by-sa/' + version + '/',
            })
            print(ident, flush=True)
    manifest.write_text(
        json.dumps(records, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
