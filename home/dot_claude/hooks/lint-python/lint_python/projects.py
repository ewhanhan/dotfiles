"""Find out which project code belongs to, and which Python it uses."""

from __future__ import annotations

import functools
import re
import shutil
import sys
import tempfile
import tomllib
from dataclasses import dataclass, replace
from pathlib import Path
from typing import TYPE_CHECKING, Any

from packaging.specifiers import InvalidSpecifier, SpecifierSet

from .processes import ENV, read_output

if TYPE_CHECKING:
    from .commands import Snippet

# A folder with one of these is the root of a project.
PROJECT_MARKERS = ("pyproject.toml", ".git")

# https://peps.python.org/pep-0723/#reference-implementation
SCRIPT_METADATA = re.compile(
    r"^# /// script$\s(?P<content>(^#(| .*)$\s)+)^# ///$", re.MULTILINE
)

OWN_VERSION = f"{sys.version_info.major}.{sys.version_info.minor}"

# A project can name a patch release, as in: >=3.9.2
KNOWN_VERSIONS = [
    f"3.{minor}.{patch}"
    for minor in range(7, sys.version_info.minor + 5)
    for patch in range(40)
]

# venv calls it version, and uv and virtualenv call it version_info.
VENV_VERSION = re.compile(
    r"^version(_info)?\s*=\s*(?P<version>\d+\.\d+)", re.MULTILINE
)

PROBE = """\
import sys
print(sys.prefix)
print("%d.%d" % sys.version_info[:2])
"""


@dataclass(frozen=True)
class Python:
    """A Python installation or virtual environment."""

    prefix: Path
    version: str


@dataclass(frozen=True)
class Target:
    """The project that code belongs to, which decides how to check it."""

    root: Path
    version: str
    # None for a script that lists its own packages. ty then installs them.
    python: Path | None
    # Where Python looks for modules first, if that is not the root.
    imports: Path | None = None
    # The Python versions that such a script supports.
    script_versions: str = ""

    def move(self, root: Path) -> Target:
        """Return the same target for a copy of the project."""
        if self.imports is None:
            return replace(self, root=root)
        imports = root / self.imports.relative_to(self.root)
        return replace(self, root=root, imports=imports)


# === PYTHONS ===


def read_venv(folder: Path) -> Python | None:
    """Return the virtual environment in a folder, if there is one."""
    config = folder / "pyvenv.cfg"
    # ty fails without a folder for packages.
    has_packages = any(folder.glob("lib*/python*/site-packages"))
    if not has_packages or not config.is_file():
        return None
    text = config.read_text(encoding="utf-8", errors="replace")
    found = VENV_VERSION.search(text)
    return None if found is None else Python(folder, found["version"])


def read_python(path: Path, root: Path) -> Python | None:
    """Return what is known about an interpreter, or None if it does not work.

    Never run one that the project contains. This hook works before the user can
    refuse a command, so it must not run code of a project.
    """
    venv = read_venv(path.parent.parent)
    if venv is not None or path.is_relative_to(root):
        return venv
    # The answer of a version manager, such as mise, depends on the folder.
    output = read_output(path, "-I", "-c", PROBE, folder=root)
    if output is None:
        return None
    prefix, version = output.splitlines()
    return Python(Path(prefix), version)


@functools.cache
def find_python(root: Path) -> Python:
    """Return the Python that a project uses.

    That is its virtual environment, or else the Python that the user gets in
    this folder.
    """
    # Like uv, also look in the folders above.
    folders = [root / ".venv", root / "venv"]
    folders += [parent / ".venv" for parent in root.parents]
    for folder in folders:
        venv = read_venv(folder)
        if venv is not None:
            return venv
    path = shutil.which("python3", path=ENV["PATH"])
    found = None if path is None else read_python(Path(path), root)
    return found or Python(Path(sys.base_prefix), OWN_VERSION)


# === VERSIONS ===


def find_oldest(requires_python: object) -> str | None:
    """Return the oldest Python version that `requires-python` allows."""
    if not isinstance(requires_python, str) or not requires_python:
        return None
    try:
        allowed = SpecifierSet(requires_python).filter(KNOWN_VERSIONS)
    except InvalidSpecifier:
        return None
    oldest = next(iter(allowed), None)
    return None if oldest is None else oldest.rpartition(".")[0]


def parse_toml(text: str) -> dict[str, Any]:
    """Return the data in TOML text. Broken text has none."""
    try:
        return tomllib.loads(text)
    except tomllib.TOMLDecodeError:
        return {}


def read_project_version(root: Path) -> str | None:
    """Return the oldest Python version that a project supports."""
    path = root / "pyproject.toml"
    if not path.is_file():
        return None
    text = path.read_text(encoding="utf-8", errors="replace")
    project = parse_toml(text).get("project")
    if not isinstance(project, dict):
        return None
    return find_oldest(project.get("requires-python"))


def read_script_versions(code: str) -> str | None:
    """Return the Python versions that a script supports.

    Return None for code that is not a script with its own packages.
    """
    found = SCRIPT_METADATA.search(code)
    if found is None:
        return None
    lines = found["content"].splitlines()
    text = "\n".join(line.removeprefix("#").removeprefix(" ") for line in lines)
    versions = parse_toml(text).get("requires-python")
    if isinstance(versions, str) and find_oldest(versions) is not None:
        return versions
    # uv runs a script that names no version with a recent Python.
    return f">={OWN_VERSION}"


# === TARGETS ===


def find_root(folder: Path) -> Path:
    """Return the root of the project that a folder is in."""
    for parent in (folder, *folder.parents):
        if any((parent / marker).exists() for marker in PROJECT_MARKERS):
            return parent
    return folder


def find_script_target(path: Path, code: str) -> Target | None:
    """Return how to check a script that lists its own packages."""
    versions = read_script_versions(code)
    if versions is None:
        return None
    return Target(
        root=find_root(path.parent),
        version=find_oldest(versions) or OWN_VERSION,
        python=None,
        imports=path.parent,
        script_versions=versions,
    )


def find_file_target(path: Path, code: str) -> Target:
    """Return how to check a file."""
    script = find_script_target(path, code)
    if script is not None:
        return script
    root = find_root(path.parent)
    python = find_python(root)
    version = read_project_version(root) or python.version
    return Target(root, version, python.prefix)


def find_snippet_target(snippet: Snippet) -> Target:
    """Return how to check code that a command contains.

    Only one Python runs this code, so the other versions that the project
    supports do not matter.
    """
    # Without a known folder, use the Python that the user gets elsewhere.
    folder = snippet.folder or Path(tempfile.gettempdir()).resolve()
    script = find_script_target(folder / "snippet.py", snippet.code)
    if script is not None:
        return script
    root = find_root(folder)
    # An unknown project can contain the interpreter, so do not run it.
    path = snippet.python if snippet.folder else None
    named = None if path is None else read_python(path, root)
    python = named or find_python(root)
    version = snippet.version or python.version
    # Python imports from the folder that it runs in.
    return Target(root, version, python.prefix, imports=folder)
