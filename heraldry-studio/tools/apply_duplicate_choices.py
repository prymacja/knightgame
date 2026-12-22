"""Preview or apply choices exported from the visual charge review.

Run with the downloaded JSON path. Add --apply to update studio.js, then
rebuild the native catalog using the commands in README.md.
"""
import argparse
import difflib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFESTS = ("catalog", "charges-extra", "charges-coverage", "charges-ai",
             "charges-reference", "charges-medieval", "charges-boreyko", "charges-site")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("choices", type=Path)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    ids = {row["id"] for name in MANIFESTS for row in json.loads(
        (ROOT / "assets" / (name + ".json")).read_text(encoding="utf-8-sig"))}
    path = ROOT / "studio.js"
    original = path.read_text(encoding="utf-8-sig")
    match = re.search(r"const ART_ALIASES = \{(.*?)\};", original, re.S)
    if not match:
        raise SystemExit("Cannot find the charge aliases")
    aliases = dict(re.findall(r"'([^']+)':'([^']+)'", match[1]))
    hidden_match = re.search(r"const USER_HIDDEN_ART = new Set\(\[(.*?)\]\);", original, re.S)
    if not hidden_match:
        raise SystemExit("Cannot find the hidden charge list")
    hidden = set(re.findall(r"'([^']+)'", hidden_match[1]))
    seen = set()
    for group in json.loads(args.choices.read_text(encoding="utf-8-sig"))["groups"]:
        options, keep = group["options"], group["keep"]
        if (not options or len(set(options)) != len(options) or len(set(keep)) != len(keep)
                or not set(keep) <= set(options) or not set(options) <= ids
                or seen.intersection(options)):
            raise SystemExit("Invalid or repeated group in choices")
        seen.update(options)
        for key in options:
            aliases.pop(key, None)
            hidden.discard(key)
        if not keep:
            hidden.update(options)
            continue
        for key in options:
            if key not in keep:
                aliases[key] = keep[0]
    block = "const ART_ALIASES = {\n" + "".join(
        f"  '{key}':'{value}',\n" for key, value in sorted(aliases.items())) + "}"
    updated = original[:match.start()] + block + original[match.end() - 1:]
    hidden_block = "const USER_HIDDEN_ART = new Set([\n" + "".join(
        f"  '{key}',\n" for key in sorted(hidden)) + "]);"
    updated = re.sub(r"const USER_HIDDEN_ART = new Set\(\[.*?\]\);", lambda _: hidden_block, updated, count=1, flags=re.S)
    if args.apply:
        path.write_text(updated, encoding="utf-8", newline="\n")
        print("Updated", path)
    else:
        print("".join(difflib.unified_diff(original.splitlines(True), updated.splitlines(True),
                                           fromfile="studio.js", tofile="studio.js")), end="")


if __name__ == "__main__":
    main()
