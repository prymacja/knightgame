"""Rebuild the historical European reference selection from the source studies.

The original records remain available for provenance. Designs with excluded
symbols or lettering are never offered in either studio.
"""
import json
from pathlib import Path

ASSETS = Path(__file__).resolve().parents[1] / "assets"
EXCLUDED = {
    "yin-yang", "ugandan-shield-emblem", "roman-letters-spqr",
    "maple-leaves-conjoined", "reference-maple-leaf", "reference-fasces",
    "coverage-icicle", "helm-and-mantling-2", "helm-and-mantling-3",
    "helm-and-mantling-4", "studio-helm", "studio-crown",
}
# Modern national emblems, flags, and other imagery outside the scope.
EXCLUDED_REFERENCES = {
    "ih-nz-01-jpg", "ih-nz-02-jpg", "ih-penhold-jpg", "ih-rennes-01-jpg",
    "ih-home-canada", "ih-home-canada-achievement", "ih-home-uganda",
    "ih-home-alabama", "ih-home-malta", "ih-home-niels-bohr", "ih-home-rome",
    "ih-home-rennes-le-ch-teau", "ih-home-king-of-morocco-modern-achievement",
    "ih-home-paul-mccartney", "ih-home-duke-of-wellington",
    "ih-study-canadianheraldicauthority-jpg", "ih-study-iceland-gif",
    "ih-study-bogus-08-jpg",
}
REFERENCE_FILES = ("international-presets", "international-home-presets", "international-studies")


def allowed(value):
    if isinstance(value, dict):
        if value.get("art") in EXCLUDED or value.get("charge") in EXCLUDED:
            return False
        if value.get("type") == "lettering":
            return False
        return all(allowed(v) for v in value.values())
    return all(allowed(v) for v in value) if isinstance(value, list) else True


ids = []
for name in REFERENCE_FILES:
    rows = json.loads((ASSETS / (name + ".json")).read_text(encoding="utf-8-sig"))
    ids.extend(row["id"] for row in rows if row.get("design")
               and row["id"] not in EXCLUDED_REFERENCES and allowed(row["design"]))
(ASSETS / "reference-scope.json").write_text(json.dumps(ids, indent=2) + "\n", encoding="utf-8")
print("Selected", len(ids), "reference studies")
