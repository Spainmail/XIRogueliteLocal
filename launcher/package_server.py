"""Packs a built server into the zip that the launcher installs, with its checksum file beside it.

Run it from a full checkout, submodules included, after building the server:

    python launcher/package_server.py v0.1.0

It packs what git tracks, the enum scripts that the build generates, the programs with their DLLs,
and a private copy of Python for the database updates. Local settings, logs and keys stay out.
"""

import argparse
import hashlib
import io
import os
import pathlib
import subprocess
import sys
import tempfile
import urllib.request
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSET = "roguelite-server-win64.zip"
PROGRAMS = ["xi_connect", "xi_map", "xi_profile", "xi_search", "xi_world"]
TRACKED = [
    "LICENSE", "README.md", "data", "launcher/addons", "launcher/item_levels.txt", "launcher/item_text.txt", "launcher/trait_ranks.txt", "modules", "res", "scripts", "settings/default", "sql",
    "tools/dbtool.py", "tools/migrations", "tools/player_migrate.py", ":(glob)*.dll",
]  # fmt: skip
MESHES = {"navmeshes": ".nav", "ximeshes": ".ximesh"}
DEBUG_DLL = "libzmq-d_64.dll"

# The Python Software Foundation publishes this package for exactly this use
PYTHON = "3.14.11"
PYTHON_SHA256 = "8a4fa1ea5416120d30b6488ac4757cd0ccca3f132e3b7da22d696ccad30090ae"
MARIADB = "1.1.15"


def git(*args: str) -> str:
    done = subprocess.run(
        ["git", "-C", str(ROOT), *args], capture_output=True, text=True, check=True
    )
    return done.stdout


def server_files() -> list[str]:
    files = [
        name
        for name in git("ls-files", "-z", "--", *TRACKED).split("\0")
        if name and name != DEBUG_DLL
    ]
    files += [name + ".exe" for name in PROGRAMS]

    enums = [
        path.relative_to(ROOT).as_posix()
        for path in ROOT.glob("scripts/enum/*.codegen.lua")
    ]
    if not enums:
        sys.exit("scripts/enum has no generated files. Build the server first.")
    files += enums

    for folder, kind in MESHES.items():
        meshes = [
            path.relative_to(ROOT).as_posix()
            for path in (ROOT / folder).iterdir()
            if path.suffix == kind
        ]
        if not meshes:
            sys.exit(f"{folder} is empty. Run: git submodule update --init --depth 1")
        files += meshes
        files += [
            f"{folder}/{name}"
            for name in ("LICENSE", "README.md")
            if (ROOT / folder / name).is_file()
        ]

    missing = [name for name in files if not (ROOT / name).is_file()]
    if missing:
        sys.exit("Missing: " + ", ".join(missing[:10]))
    return sorted(set(files))


def python_files(folder: pathlib.Path) -> None:
    url = (
        f"https://api.nuget.org/v3-flatcontainer/python/{PYTHON}/python.{PYTHON}.nupkg"
    )
    with urllib.request.urlopen(url, timeout=120) as answer:
        package = answer.read()
    if hashlib.sha256(package).hexdigest() != PYTHON_SHA256:
        sys.exit("The Python package does not match its checksum.")
    skip = (
        "tools/Lib/ensurepip/",
        "tools/Lib/test/",
        "tools/Lib/site-packages/",
        "tools/Scripts/",
        "tools/include/",
        "tools/libs/",
    )
    with zipfile.ZipFile(io.BytesIO(package)) as archive:
        for name in archive.namelist():
            if (
                name.startswith("tools/")
                and not name.startswith(skip)
                and not name.endswith("/")
            ):
                target = folder / name.removeprefix("tools/")
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(archive.read(name))
    subprocess.run(
        [
            sys.executable, "-m", "pip", "install", "--quiet", "--disable-pip-version-check",
            "--target", str(folder / "Lib" / "site-packages"), "--only-binary=:all:", "--platform", "win_amd64",
            "--python-version", PYTHON.rpartition(".")[0], f"mariadb=={MARIADB}",
        ],
        check=True,
    )  # fmt: skip


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Pack a built server for the launcher."
    )
    parser.add_argument("version", help="the release's name, for example v0.1.0")
    parser.add_argument("--out", type=pathlib.Path, default=ROOT / "launcher" / "dist")
    args = parser.parse_args()

    files = server_files()
    args.out.mkdir(parents=True, exist_ok=True)
    package = args.out / ASSET
    commit = git("rev-parse", "HEAD").strip()
    version = f"{args.version} ({commit[:8]})\n\nSource code: {os.environ.get('SOURCE_URL', 'git commit ' + commit)}\n"

    with tempfile.TemporaryDirectory() as temporary, zipfile.ZipFile(
        package, "w", zipfile.ZIP_DEFLATED, compresslevel=6
    ) as archive:
        python = pathlib.Path(temporary)
        python_files(python)
        for name in files:
            archive.write(ROOT / name, "server/" + name)
        for path in sorted(python.rglob("*")):
            if path.is_file():
                archive.write(
                    path, "server/python/" + path.relative_to(python).as_posix()
                )
        archive.writestr("server/VERSION.txt", version)

    with package.open("rb") as file:
        digest = hashlib.file_digest(file, "sha256").hexdigest()
    package.with_name(ASSET + ".sha256").write_text(
        f"{digest}  {ASSET}\n", encoding="ascii", newline="\n"
    )
    print(
        f"{package}: {len(files)} server files, {package.stat().st_size / 1e6:.0f} MB, sha256 {digest}"
    )


if __name__ == "__main__":
    main()
