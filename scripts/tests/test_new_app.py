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


def git_repo_from(fixture: Path, dest: Path, extra_apt: str = "") -> Path:
    """A git repo on branch main holding the fixture and an MIT LICENSE.

    extra_apt is added to the front of system-deps.apt."""
    shutil.copytree(fixture, dest)
    if extra_apt:
        manifest = dest / "Cargo.toml"
        text = manifest.read_text().replace("system-deps.apt = [\n", f'system-deps.apt = [\n  "{extra_apt}",\n')
        manifest.write_text(text)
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

    def test_rust_version_from_toolchain_file(self):
        p = new_app.read_product(FIXTURES / "toolchain-only")
        self.assertEqual(p.rust_version, "1.100.0")
        self.assertIn("rust-version", "\n".join(new_app.check_contract(p)))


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
        self.assertEqual(new_app.map_deps(BOWLINGBOX_APT, self.table), ([], [], []))

    def test_map_deps_unknown(self):
        self.assertEqual(new_app.map_deps(["libfoo1"], self.table), ([], [], ["libfoo1"]))

    def test_map_deps_lidar_like(self):
        self.assertEqual(new_app.map_deps(["libudev1"], self.table), (["libudev"], ["udev"], []))

    def test_load_map_rejects_bad_rows(self):
        for row in ("libfoo1", "libfoo1 foo foo-native extra"):
            with self.subTest(row=row), tempfile.NamedTemporaryFile("w", suffix=".map") as f:
                f.write(f"# comment\n{row}\n")
                f.flush()
                with self.assertRaisesRegex(ValueError, ":2:"):
                    new_app.load_map(Path(f.name))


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

    def test_recipe_has_build_and_runtime_deps(self):
        repo = git_repo_from(FIXTURES / "kiosk-ready", self.tmp / "lidar", extra_apt="libudev1")
        self.assertEqual(new_app.main(["lidar", str(repo), "main", "--out", str(self.out)]), 0)
        recipe = (self.out / "meta-lidar" / "recipes-apps" / "lidar" / "lidar_git.bb").read_text()
        self.assertIn('DEPENDS:append = " udev"', recipe)
        self.assertIn('RDEPENDS:${PN}:append = " libudev"', recipe)

    def test_next_steps_name_the_out_layer(self):
        self.assertEqual(new_app.layer_arg(new_app.TOP / "meta-x"), "meta-x")
        self.assertEqual(new_app.layer_arg(self.out / "meta-x"), str(self.out / "meta-x"))

    def test_malformed_map_exits_2(self):
        bad_map = self.tmp / "bad.map"
        bad_map.write_text("libudev1\n")
        repo = git_repo_from(FIXTURES / "kiosk-ready", self.tmp / "ready")
        with mock.patch.object(new_app, "MAP_FILE", bad_map):
            self.assertEqual(new_app.main(["x", str(repo), "main", "--out", str(self.out)]), 2)
        self.assertEqual(list(self.out.iterdir()), [])

    def test_missing_cargo_toml_exits_2(self):
        repo = self.tmp / "empty"
        repo.mkdir()
        (repo / "README").write_text("no manifest\n")
        env = {**os.environ, **GIT_ENV}
        for cmd in (["init", "-q", "-b", "main"], ["add", "."], ["commit", "-q", "-m", "init"]):
            subprocess.run(["git", "-C", str(repo), *cmd], check=True, env=env)
        self.assertEqual(new_app.main(["x", str(repo), "main", "--out", str(self.out)]), 2)
        self.assertEqual(list(self.out.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
