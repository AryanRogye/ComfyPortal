import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


NOTES = Path(__file__).resolve().parents[2] / "WhatsNew"


class WhatsNewConfigTests(unittest.TestCase):
    def test_all_committed_configs_match_the_release_notes(self):
        subprocess.run(
            [sys.executable, NOTES / "generate_configs.py", "--check"], check=True
        )

    def test_generates_named_and_unnamed_sections_with_inline_bold(self):
        with tempfile.TemporaryDirectory() as directory:
            notes = Path(directory)
            script = shutil.copy(NOTES / "generate_configs.py", notes)
            (notes / "2.0.md").write_text(
                "# ComfyPortal 2.0\n\nAn introduction.\n\n"
                "- **Split tabs:** Choose **Unsplit** to close the extra pane.\n"
                "### Appearance\n"
                "- **A new look.** Try dark mode.\n",
                encoding="utf-8",
            )

            subprocess.run([sys.executable, script], check=True)

            config_path = notes / "ReleaseNotes" / "2.0.json"
            config = json.loads(config_path.read_text(encoding="utf-8"))
            self.assertEqual(config["intro"], "An introduction.")
            first, second = config["sections"]
            self.assertNotIn("heading", first)
            self.assertEqual(first["entries"][0], {
                "title": "Split tabs",
                "description": [
                    {"text": "Choose ", "bold": False},
                    {"text": "Unsplit", "bold": True},
                    {"text": " to close the extra pane.", "bold": False},
                ],
            })
            self.assertEqual(second["heading"], "Appearance")
            self.assertEqual(second["entries"][0]["title"], "A new look.")

            (notes / "2.0.md").unlink()
            subprocess.run([sys.executable, script], check=True)
            self.assertFalse(config_path.exists())


if __name__ == "__main__":
    unittest.main()
