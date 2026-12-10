"""Tests for scripts/new_app.py. Run: python3 -m unittest scripts/tests/test_new_app.py -v"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPTS = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(SCRIPTS))

import new_app  # noqa: E402

FIXTURES = SCRIPTS / "tests" / "fixtures" / "apps"
BOWLINGBOX_APT = [
    "libxkbcommon0",
    "libwayland-client0",
    "libx11-6",
    "libxcursor1",
    "libxrandr2",
    "libxi6",
    "libvulkan1",
    "libgl1",
]
GIT_ENV = {
    "GIT_AUTHOR_NAME": "test",
    "GIT_AUTHOR_EMAIL": "test@users.noreply.github.com",
    "GIT_COMMITTER_NAME": "test",
    "GIT_COMMITTER_EMAIL": "test@users.noreply.github.com",
}


def git_repo_from(fixture: Path, dest: Path) -> Path:
    """A git repo on branch main holding the fixture and an MIT LICENSE."""
    shutil.copytree(fixture, dest)
    (dest / "LICENSE").write_text("MIT License\n")
    env = {**os.environ, **GIT_ENV}
    for cmd in (["init", "-q", "-b", "main"], ["add", "."], ["commit", "-q", "-m", "init"]):
        subprocess.run(["git", "-C", str(dest), *cmd], check=True, env=env)
    return dest


class ReadProductTest(unittest.TestCase):
    def test_read_product_bowlingbox_shape(self):
        p = new_app.read_product(FIXTURES / "kiosk-ready")
        self.assertEqual(p.main_app, "bowlingbox")
        self.assertEqual(p.buildkit_tag, "v0.3.1")
        self.assertEqual(p.rust_version, "1.92.0")
        self.assertTrue(p.eframe.startswith("0.35"))
        self.assertTrue(p.wgpu.startswith("29."))


class ContractTest(unittest.TestCase):
    def test_contract_accepts_kiosk_ready(self):
        self.assertEqual(new_app.check_contract(new_app.read_product(FIXTURES / "kiosk-ready")), [])

    def test_contract_rejects_fresh_template(self):
        msgs = "\n".join(new_app.check_contract(new_app.read_product(FIXTURES / "fresh")))
        for word in ("rust-version", "eframe", "wayland"):
            self.assertIn(word, msgs)


class MapDepsTest(unittest.TestCase):
    def setUp(self):
        self.table = new_app.load_map(SCRIPTS / "deb-to-yocto.map")

    def test_map_deps_bowlingbox(self):
        self.assertEqual(new_app.map_deps(BOWLINGBOX_APT, self.table), ([], []))

    def test_map_deps_unknown(self):
        self.assertEqual(new_app.map_deps(["libfoo1"], self.table), ([], ["libfoo1"]))

    def test_map_deps_lidar_like(self):
        self.assertEqual(new_app.map_deps(["libudev1"], self.table), (["libudev"], []))


class MainTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.out = self.tmp / "out"
        self.out.mkdir()
        patches = [
            mock.patch.object(new_app, "APPS_DIR", self.tmp / "apps"),
            mock.patch.object(new_app, "buildkit_srcrev", return_value="0" * 40),
        ]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def test_no_output_on_contract_failure(self):
        repo = git_repo_from(FIXTURES / "fresh", self.tmp / "fresh")
        self.assertEqual(new_app.main(["demo", str(repo), "main", "--out", str(self.out)]), 1)
        self.assertEqual(list(self.out.iterdir()), [])

    def test_refuses_existing_layer(self):
        repo = git_repo_from(FIXTURES / "kiosk-ready", self.tmp / "ready")
        (self.out / "meta-x").mkdir()
        args = ["x", str(repo), "main", "--out", str(self.out)]
        self.assertEqual(new_app.main(args), 3)
        self.assertEqual(new_app.main([*args, "--force"]), 0)
        self.assertTrue((self.out / "meta-x" / "recipes-apps" / "x" / "x_git.bb").is_file())


if __name__ == "__main__":
    unittest.main()
