import contextlib
import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

TOOLS = Path(__file__).resolve().parents[1] / "tools"
spec = importlib.util.spec_from_file_location("apply_choices", TOOLS / "apply_duplicate_choices.py")
choices = importlib.util.module_from_spec(spec)
spec.loader.exec_module(choices)


class DuplicateChoicesTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "assets").mkdir()
        for name in choices.MANIFESTS:
            rows = [{"id": key} for key in ("a", "b", "c", "d", "other")] if name == "catalog" else []
            (self.root / "assets" / (name + ".json")).write_text(json.dumps(rows))
        self.studio = self.root / "studio.js"
        self.studio.write_text("const USER_HIDDEN_ART = new Set(['other']);\n"
                               "const ART_ALIASES = {'b':'a'};\n")

    def apply(self, groups, write=True):
        selection = self.root / "choices.json"
        selection.write_text(json.dumps({"groups": groups}))
        args = ["apply_duplicate_choices.py", str(selection)] + (["--apply"] if write else [])
        with patch.object(choices, "ROOT", self.root), patch.object(sys, "argv", args), contextlib.redirect_stdout(io.StringIO()):
            choices.main()
        return self.studio.read_text()

    def test_empty_group_hides_all_and_preserves_other_choices(self):
        text = self.apply([{"options": ["a", "b"], "keep": []}])
        self.assertIn("'a',", text)
        self.assertIn("'b',", text)
        self.assertIn("'other',", text)
        self.assertNotIn("'b':'a'", text)

    def test_multiple_choices_can_restore_hidden_art(self):
        self.apply([{"options": ["a", "b"], "keep": []}])
        text = self.apply([{"options": ["a", "b", "c", "d"], "keep": ["b", "c"]}])
        self.assertIn("'a':'b'", text)
        self.assertIn("'d':'b'", text)
        self.assertIn("'other',", text)
        self.assertNotIn("'a',", text)

    def test_invalid_input_never_writes(self):
        before = self.studio.read_text()
        with self.assertRaises(SystemExit):
            self.apply([{"options": ["a", "b"], "keep": ["c"]}])
        self.assertEqual(self.studio.read_text(), before)

    def test_preview_does_not_write(self):
        before = self.studio.read_text()
        self.assertEqual(self.apply([{"options": ["a", "b"], "keep": []}], False), before)


if __name__ == "__main__":
    unittest.main()
