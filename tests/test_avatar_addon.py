import hashlib
import json
from pathlib import Path
import unittest


class AvatarAddonPin(unittest.TestCase):
    def test_vendored_files_match_pin(self):
        root = Path(__file__).resolve().parents[1]
        addon = root / "game/addons/avatar_workshop"
        pin = json.loads((addon / "source.json").read_text())
        self.assertRegex(pin["commit"], r"^[0-9a-f]{40}$")
        self.assertEqual(pin["license"], "MIT OR Apache-2.0")
        for name, record in pin["files"].items():
            with self.subTest(file=name):
                self.assertEqual(hashlib.sha256((addon / name).read_bytes()).hexdigest(), record["sha256"])
        self.assertRegex(pin["archive_sha256"], r"^[0-9a-f]{64}$")
        self.assertEqual(set(pin["files"]), {"LICENSE-AudioLink", "LICENSE-UniVRM", "LICENSE-three-vrm", "LICENSE-Poiyomi", "LICENSE-lilToon", "avatar_core.gdextension", "avatar_core.gdextension.uid", "avatar_scene.gd", "avatar_scene.gd.uid", "mtoon.gd", "mtoon.gd.uid", "mtoon.gdshaderinc", "mtoon.gdshaderinc.uid", "particle_billboard.gdshaderinc", "particle_billboard.gdshaderinc.uid", "particles.gdshaderinc", "particles.gdshaderinc.uid", "render_state.gd", "render_state.gd.uid", "sps.gd", "sps.gd.uid", "sps.gdshaderinc", "sps.gdshaderinc.uid", "sps_standard.gdshaderinc", "sps_standard.gdshaderinc.uid", "square_root_blend.gdshaderinc", "square_root_blend.gdshaderinc.uid", "toon.gd", "toon.gd.uid", "toon.gdshaderinc", "toon.gdshaderinc.uid", "toon_standard.gd", "toon_standard.gd.uid", "toon_standard.gdshaderinc", "toon_standard.gdshaderinc.uid", "unity_space.gdshaderinc", "unity_space.gdshaderinc.uid", "LICENSE-MIT", "LICENSE-APACHE", "unity-synthetic.glb"})
        notices = (root / "LICENSE-avatar-workshop").read_text()
        for name in ("LICENSE-MIT", "LICENSE-APACHE", "LICENSE-three-vrm", "LICENSE-UniVRM", "LICENSE-AudioLink", "LICENSE-Poiyomi", "LICENSE-lilToon"):
            self.assertIn((addon / name).read_text(), notices)
