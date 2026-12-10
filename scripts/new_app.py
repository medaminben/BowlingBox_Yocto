"""Generates an app layer meta-<name>/ for a buildkit-rust product.

Usage: scripts/new-app.sh <name> <git-url-or-local-path> [branch] [--force] [--out <dir>]

The product is cloned into build/apps/<name>. If it meets the kiosk contract,
meta-<name>/ gets layer.conf, app.conf, the recipe and its crate list.
Exit 0: layer written. 1: contract not met (nothing written).
2: usage, fetch or input error. 3: meta-<name>/ exists and no --force.
"""
import argparse
import hashlib
import re
import shutil
import subprocess
import sys
import tomllib
from dataclasses import dataclass
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
TOP = SCRIPTS.parent
APPS_DIR = TOP / "build" / "apps"
TEMPLATES = SCRIPTS / "templates" / "app"
MAP_FILE = SCRIPTS / "deb-to-yocto.map"
BUILDKIT_REPO = "https://github.com/medaminben/buildkit-rust"
LICENSE_FILES = ("LICENSE", "LICENSE.md", "LICENSE.txt", "LICENSE-MIT", "COPYING")
MAX_RUST = (1, 92)

KIOSK_REMINDER = """\
The app must handle --kiosk itself (models: Bowlingbox_R b718470, e68b3d4, 0824871):
  - fullscreen on the first real monitor, sized by the app: there is no window manager
  - skip winit's placeholder monitor when picking that monitor
  - no quit keys (Esc, Ctrl+Q)"""


class FetchError(Exception):
    pass


@dataclass
class Product:
    main_app: str
    apt_deps: list[str]
    rust_version: str | None
    buildkit_tag: str | None
    eframe: str | None
    wgpu: str | None
    default_features: list[str]
    git_deps: list[str]
    version: str
    summary: str
    license: str | None
    repo: str


def load_toml(path: Path) -> dict:
    with open(path, "rb") as f:
        return tomllib.load(f)


def member_manifests(repo: Path, root: dict) -> list[Path]:
    patterns = root.get("workspace", {}).get("members", [])
    return [m for p in patterns for m in sorted(repo.glob(f"{p}/Cargo.toml"))]


def find_app(repo: Path, root: dict, main_app: str) -> dict:
    if root.get("package", {}).get("name") == main_app:
        return root
    for path in member_manifests(repo, root):
        manifest = load_toml(path)
        if manifest.get("package", {}).get("name") == main_app:
            return manifest
    return {}


def resolve_dep(dep: str | dict | None, ws_deps: dict, name: str) -> dict:
    """A dependency table, merged with [workspace.dependencies] for workspace = true."""
    if dep is None:
        return {}
    if isinstance(dep, str):
        return {"version": dep}
    if dep.get("workspace"):
        base = resolve_dep(ws_deps.get(name), {}, name)
        feats = base.get("features", []) + dep.get("features", [])
        return {**base, **{k: v for k, v in dep.items() if k != "workspace"}, "features": feats}
    return dep


def package_field(app: dict, ws_package: dict, key: str) -> str | None:
    value = app.get("package", {}).get(key)
    # Absent, or {workspace = true}: the workspace's value
    return ws_package.get(key) if value is None or isinstance(value, dict) else value


def lock_versions(lock: dict, name: str) -> str | None:
    versions = [p["version"] for p in lock.get("package", []) if p["name"] == name]
    return ", ".join(versions) or None


def lock_git_deps(lock: dict) -> list[str]:
    return [
        f'{p["name"]} {p["source"]}'
        for p in lock.get("package", [])
        if p.get("source", "").startswith("git+") and p["name"] != "buildkit"
    ]


def eframe_features(dep: dict) -> list[str]:
    """The eframe features a --no-default-features build of the app turns on."""
    if not dep:
        return []
    feats = list(dep.get("features", []))
    return feats if dep.get("default-features", True) is False else ["default", *feats]


def toolchain_channel(repo: Path) -> str | None:
    path = repo / "rust-toolchain.toml"
    return load_toml(path).get("toolchain", {}).get("channel") if path.exists() else None


def read_product(repo: Path) -> Product:
    root = load_toml(repo / "Cargo.toml")
    ws = root.get("workspace", {})
    ws_package = ws.get("package", {})
    ws_deps = ws.get("dependencies", {})
    bk = ws.get("metadata", {}).get("bk", {}).get("package", {})
    main_app = bk.get("main-app") or root.get("package", {}).get("name", "")
    app = find_app(repo, root, main_app)
    lock_path = repo / "Cargo.lock"
    lock = load_toml(lock_path) if lock_path.exists() else {}
    buildkit = resolve_dep(app.get("build-dependencies", {}).get("buildkit"), ws_deps, "buildkit")
    eframe = resolve_dep(app.get("dependencies", {}).get("eframe"), ws_deps, "eframe")
    display = bk.get("display-name") or main_app
    return Product(
        main_app=main_app,
        apt_deps=list(bk.get("system-deps", {}).get("apt", [])),
        rust_version=package_field(app, ws_package, "rust-version") or toolchain_channel(repo),
        buildkit_tag=buildkit.get("tag"),
        eframe=lock_versions(lock, "eframe"),
        wgpu=lock_versions(lock, "wgpu"),
        default_features=eframe_features(eframe),
        git_deps=lock_git_deps(lock),
        version=package_field(app, ws_package, "version") or "0.0.0",
        summary=package_field(app, ws_package, "description") or f"{display} kiosk app",
        license=package_field(app, ws_package, "license"),
        repo=ws.get("metadata", {}).get("buildkit", {}).get("repo", ""),
    )


def version_tuple(version: str) -> tuple[int, ...]:
    return tuple(int(x) for x in re.findall(r"\d+", version)[:2])


def check_lock(name: str, versions: str | None, prefix: str) -> list[str]:
    if versions is None:
        return [f"{name}: not in Cargo.lock; the kiosk needs {name} {prefix}x"]
    if all(v.startswith(prefix) for v in versions.split(", ")):
        return []
    return [f"{name}: Cargo.lock has {versions}; the kiosk needs {name} {prefix}x"]


def check_features(feats: list[str]) -> list[str]:
    msgs = []
    if "default" in feats:
        msgs.append("eframe: its default features are on and bring the `wayland` backend; "
                    'use default-features = false with features = ["wgpu", "default_fonts", "x11"]')
    if "wayland" in feats:
        msgs.append("eframe: the `wayland` feature is on outside the app's default features; "
                    "the kiosk build is X11 only")
    if "default" not in feats and "x11" not in feats:
        msgs.append("eframe: the `x11` feature is off; the kiosk build is X11 only")
    return msgs


def check_contract(p: Product) -> list[str]:
    msgs = []
    if not p.main_app:
        msgs.append("main-app: [workspace.metadata.bk.package] main-app is not set")
    if p.rust_version is None:
        msgs.append("rust-version: not set; the kiosk builds with Rust 1.92")
    elif not version_tuple(p.rust_version):
        msgs.append(f"rust-version: {p.rust_version!r} is not a version; the kiosk builds with Rust 1.92")
    elif version_tuple(p.rust_version) > MAX_RUST:
        msgs.append(f"rust-version: {p.rust_version}; the kiosk builds with Rust 1.92, "
                    'set rust-version = "1.92.0" and run cargo update on Rust 1.92')
    if p.buildkit_tag is None:
        msgs.append("buildkit: the build-dependency is not pinned to a buildkit-rust tag")
    msgs += check_lock("eframe", p.eframe, "0.35.")
    msgs += check_lock("wgpu", p.wgpu, "29.")
    msgs += check_features(p.default_features)
    return msgs


def load_map(path: Path) -> dict[str, tuple[str, str | None]]:
    """Debian name -> (runtime: a Yocto package, board, none or class; build-time recipe or None)."""
    table = {}
    for number, line in enumerate(path.read_text().splitlines(), 1):
        fields = line.split("#", 1)[0].split()
        if not fields:
            continue
        if len(fields) not in (2, 3):
            raise ValueError(f"{path}:{number}: want <debian> <yocto|board|none|class> [<build recipe>]: {line}")
        table[fields[0]] = (fields[1], fields[2] if len(fields) == 3 else None)
    return table


def map_deps(apt: list[str], table: dict[str, tuple[str, str | None]]) -> tuple[list[str], list[str], list[str]]:
    """(Yocto runtime packages, build-time recipes, unknown Debian names)."""
    known = [table[d] for d in apt if d in table]
    runtime = [r for r, _ in known if r not in ("board", "none", "class")]
    build = [b for _, b in known if b]
    unknown = [d for d in apt if d not in table]
    return runtime, build, unknown


def git(*args: str, cwd: Path | None = None) -> str:
    cmd = ["git", *(["-C", str(cwd)] if cwd else []), *args]
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise FetchError(f"{' '.join(cmd)}: {result.stderr.strip()}")
    return result.stdout.strip()


def is_remote(src: str) -> bool:
    return "://" in src or src.startswith("git@")


def default_branch(src: str) -> str:
    out = git("ls-remote", "--symref", src, "HEAD")
    m = re.match(r"ref: refs/heads/(\S+)\s+HEAD", out)
    if not m:
        raise FetchError(f"{src}: no default branch; give the branch")
    return m.group(1)


def fetch(src: str, branch: str, dest: Path) -> str:
    """Clones (or updates) branch of src into dest; returns its HEAD commit."""
    if (dest / ".git").exists():
        git("fetch", "-q", src, branch, cwd=dest)
        git("checkout", "-q", "-B", branch, "FETCH_HEAD", cwd=dest)
    else:
        dest.parent.mkdir(parents=True, exist_ok=True)
        depth = ["--depth", "1"] if is_remote(src) else []
        git("clone", "-q", *depth, "--branch", branch, src, str(dest))
    return git("rev-parse", "HEAD", cwd=dest)


def github_repo(src: str) -> str | None:
    """owner/repo of a GitHub URL, else None."""
    m = re.search(r"github\.com[:/]([^/]+)/([^/]+?)(?:\.git)?/?$", src)
    return f"{m.group(1)}/{m.group(2)}" if m else None


def src_uri(src: str, clone: Path, branch: str) -> str:
    if not is_remote(src):
        return f"git://{clone};protocol=file;branch={branch};name=app"
    if repo := github_repo(src):
        return f"git://github.com/{repo}.git;protocol=https;branch={branch};name=app"
    host_path = re.sub(r"^[a-z+]+://", "", src)
    return f"git://{host_path};protocol=https;branch={branch};name=app"


def homepage(src: str, p: Product) -> str:
    repo = github_repo(src) or p.repo
    return f"https://github.com/{repo}" if repo else ""


def license_file(clone: Path, rev: str) -> tuple[str, bytes]:
    for name in LICENSE_FILES:
        result = subprocess.run(["git", "-C", str(clone), "show", f"{rev}:{name}"], capture_output=True)
        if result.returncode == 0:
            return name, result.stdout
    raise FetchError(f"{clone}: no LICENSE file at {rev} (looked for {', '.join(LICENSE_FILES)})")


def license_name(declared: str | None, text: bytes) -> str:
    if declared:
        return declared
    head = text[:200].decode(errors="replace")
    for marker, spdx in (("MIT License", "MIT"), ("Apache License", "Apache-2.0")):
        if marker in head:
            return spdx
    print("warning: unknown licence; set LICENSE in the recipe", file=sys.stderr)
    return "Unknown"


def buildkit_srcrev(tag: str) -> str:
    out = git("ls-remote", BUILDKIT_REPO, f"refs/tags/{tag}^{{}}")
    if not out:
        raise FetchError(f"{BUILDKIT_REPO}: no tag {tag}")
    return out.split()[0]


def git_dep_lines(git_deps: list[str]) -> list[str]:
    lines = ["", "# Git dependencies besides buildkit: Cargo cannot fetch during the build.",
             "# Fetch each with BitBake and add its name to SRCREV_FORMAT."]
    for dep in git_deps:
        name, source = dep.split(" ", 1)
        url, _, commit = source.removeprefix("git+").partition("#")
        host_path = re.sub(r"^[a-z]+://", "", url.split("?")[0])
        key = name.replace("-", "_")
        lines.append(f'# SRC_URI += "git://{host_path};protocol=https;nobranch=1;name={key};destsuffix={name}"')
        lines.append(f'# SRCREV_{key} = "{commit}"')
    return lines


def extra_lines(runtime: list[str], build: list[str], unknown: list[str], git_deps: list[str]) -> str:
    lines = []
    if build:
        lines += ["", "# Libraries the app links at build time (scripts/deb-to-yocto.map)",
                  f'DEPENDS:append = " {" ".join(build)}"']
    if runtime:
        lines += ["", "# Runtime libraries from the app's system-deps.apt (scripts/deb-to-yocto.map)",
                  f'RDEPENDS:${{PN}}:append = " {" ".join(runtime)}"']
    if unknown:
        lines += ["", "# Debian packages not in scripts/deb-to-yocto.map; add their Yocto",
                  f"# packages to RDEPENDS:${{PN}}:append: {' '.join(unknown)}"]
    if git_deps:
        lines += git_dep_lines(git_deps)
    return "\n".join(lines) + "\n" if lines else ""


def render(template: str, values: dict[str, str]) -> str:
    text = (TEMPLATES / template).read_text()
    for key, value in values.items():
        text = text.replace(f"@{key}@", value)
    return text


def write_layer(layer: Path, name: str, files: dict[str, str], crates: str) -> None:
    if layer.exists():
        shutil.rmtree(layer)
    recipes = layer / "recipes-apps" / name
    (layer / "conf").mkdir(parents=True)
    recipes.mkdir(parents=True)
    (layer / "conf" / "layer.conf").write_text(files["layer.conf"])
    (layer / "conf" / "app.conf").write_text(files["app.conf"])
    (recipes / f"{name}_git.bb").write_text(files["recipe.bb"])
    (recipes / f"{name}-crates.inc").write_text(crates)


def crates_inc(clone: Path, name: str) -> str:
    cmd = [sys.executable, str(SCRIPTS / "update-crates.py"), str(clone / "Cargo.lock"), name]
    return subprocess.run(cmd, capture_output=True, text=True, check=True).stdout


def parse_args(argv: list[str]) -> argparse.Namespace:
    ap = argparse.ArgumentParser(prog="new-app.sh", description="Generate meta-<name>/ for a buildkit-rust app.")
    ap.add_argument("name", help="layer and recipe name: lower case letters, digits, dashes")
    ap.add_argument("source", help="git URL or local path of the product")
    ap.add_argument("branch", nargs="?", help="branch to build; default: the repo's default branch")
    ap.add_argument("--force", action="store_true", help="replace an existing meta-<name>/")
    ap.add_argument("--out", type=Path, default=TOP, help="where meta-<name>/ goes (default: the repo root)")
    args = ap.parse_args(argv)
    if not re.fullmatch(r"[a-z][a-z0-9-]*", args.name):
        ap.error(f"name {args.name!r}: use lower case letters, digits and dashes")
    return args


def layer_arg(layer: Path) -> str:
    """KIOSK_APP_LAYER for the layer: relative to the project root if it is inside it."""
    return str(layer.relative_to(TOP)) if layer.is_relative_to(TOP) else str(layer)


def print_next(layer: Path) -> None:
    print(KIOSK_REMINDER)
    print(f"""
Next (in the container, see scripts/run-docker.sh):
  KIOSK_APP_LAYER={layer_arg(layer)} scripts/build-nano.sh   (the layer is fixed when a build directory is first set up)
  scripts/make-sdcard-image.sh""")


def generate(args: argparse.Namespace, layer: Path) -> int:
    src = args.source if is_remote(args.source) else str(Path(args.source).resolve())
    branch = args.branch or default_branch(src)
    clone = APPS_DIR / args.name
    rev = fetch(src, branch, clone)
    product = read_product(clone)
    unmet = check_contract(product)
    if unmet:
        print(f"{args.source} does not meet the kiosk contract:", file=sys.stderr)
        for msg in unmet:
            print(f"  - {msg}", file=sys.stderr)
        return 1
    lic_name, lic_text = license_file(clone, rev)
    runtime, build, unknown = map_deps(product.apt_deps, load_map(MAP_FILE))
    page = homepage(src, product)
    values = {
        "NAME": args.name,
        "MAIN_APP": product.main_app,
        "SUMMARY": product.summary,
        "HOMEPAGE": f'HOMEPAGE = "{page}"\n' if page else "",
        "LICENSE": license_name(product.license, lic_text),
        "LICENSE_FILE": lic_name,
        "LICENSE_MD5": hashlib.md5(lic_text).hexdigest(),
        "SRC_URI": src_uri(src, clone, branch),
        "SRCREV": rev,
        "BUILDKIT_TAG": product.buildkit_tag,
        "BUILDKIT_SRCREV": buildkit_srcrev(product.buildkit_tag),
        "VERSION": product.version,
        "EXTRA": extra_lines(runtime, build, unknown, product.git_deps),
    }
    files = {t.removesuffix(".in"): render(t, values) for t in ("layer.conf.in", "app.conf.in", "recipe.bb.in")}
    write_layer(layer, args.name, files, crates_inc(clone, args.name))
    if unknown:
        print(f"warning: no Yocto name for {' '.join(unknown)}; see the recipe", file=sys.stderr)
    print(f"Wrote {layer}")
    print_next(layer)
    return 0


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    layer = args.out.resolve() / f"meta-{args.name}"
    if layer.exists() and not args.force:
        print(f"{layer} exists; use --force to replace it", file=sys.stderr)
        return 3
    try:
        return generate(args, layer)
    except (FetchError, OSError, ValueError, subprocess.CalledProcessError) as e:
        print(f"error: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
