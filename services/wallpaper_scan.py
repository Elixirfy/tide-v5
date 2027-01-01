#!/usr/bin/env python3
"""Resolve the native wallpaper directory and emit bounded local preview paths."""
import os
from pathlib import Path
import re
import stat
import sys

MAX_PATHS = 40
MAX_ENTRIES = 4096
MAX_USER_DIRS_BYTES = 65536
IMAGES = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif"}
VARIABLE = re.compile(r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$([A-Za-z_][A-Za-z0-9_]*)")
CONTROL = re.compile(r"[\x00-\x1f\x7f]")
USER_DIR = re.compile(r'^\s*XDG_PICTURES_DIR=\s*"((?:[^"\\]|\\.)*)"')


def absolute(value):
    if not isinstance(value, str) or not value.startswith("/") or CONTROL.search(value):
        return ""
    try:
        value.encode("utf-8")
    except UnicodeError:
        return ""
    return value


def expand_picture_env(value, env):
    def substitute(match):
        result = env.get(match.group(1) or match.group(2), "")
        if not result:
            raise ValueError
        return result
    if "${" in VARIABLE.sub("", value):
        return ""
    try:
        value = VARIABLE.sub(substitute, value)
    except ValueError:
        return ""
    if value == "~" or value.startswith("~/"):
        value = env.get("HOME", "") + value[1:]
    return absolute(value)


def default_pictures(env):
    """Noctalia 5.8 precedence: XDG Pictures env, user-dirs file, HOME/Pictures."""
    value = expand_picture_env(env.get("XDG_PICTURES_DIR", ""), env)
    if value:
        return value
    home = absolute(env.get("HOME", ""))
    if not home:
        return ""
    config = absolute(env.get("XDG_CONFIG_HOME", "")) or os.path.join(home, ".config")
    filename = os.path.join(config, "user-dirs.dirs")
    if os.path.lexists(config) and not canonical(config):
        return ""
    try:
        fd = os.open(filename, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK)
    except FileNotFoundError:
        return os.path.join(home, "Pictures")
    except OSError:
        return ""
    try:
        with os.fdopen(fd, "rb") as stream:
            info = os.fstat(stream.fileno())
            if not stat.S_ISREG(info.st_mode) or info.st_size > MAX_USER_DIRS_BYTES:
                return ""
            raw = stream.read(MAX_USER_DIRS_BYTES + 1)
    except OSError:
        return ""
    if len(raw) > MAX_USER_DIRS_BYTES:
        return ""
    try:
        lines = raw.decode("utf-8").splitlines()
    except UnicodeError:
        return ""
    for line in lines:
        match = USER_DIR.match(line)
        if match is None:
            continue
        value = re.sub(r"\\(.)", r"\1", match.group(1))
        if value.startswith("$HOME/"):
            value = os.path.join(home, value[6:])
        if absolute(value):
            return value
    return os.path.join(home, "Pictures")


def canonical(value):
    if not absolute(value):
        return ""
    try:
        normalized = os.path.normpath(value)
        return normalized if os.path.realpath(value, strict=True) == normalized else ""
    except (OSError, ValueError):
        return ""


def directory_path(value, home, use_default):
    path = canonical(value)
    if not path or path == "/":
        return ""
    if use_default and path in {"/home", "/tmp", "/var", "/usr", "/etc", "/run", "/mnt", "/media"}:
        return ""
    if home:
        home = os.path.realpath(home)
        if os.path.commonpath((home, path)) == path:
            return ""  # Never enumerate HOME or its ancestors.
    try:
        return path if stat.S_ISDIR(os.stat(path, follow_symlinks=False).st_mode) else ""
    except OSError:
        return ""


def image_path(value):
    path = canonical(value)
    if not path or Path(path).suffix.lower() not in IMAGES:
        return ""
    try:
        return path if stat.S_ISREG(os.stat(path, follow_symlinks=False).st_mode) and os.access(path, os.R_OK) else ""
    except OSError:
        return ""


def scan(directory, current, use_default, env, previous_directory="", previous_paths=()):
    """Keep the bounded same-folder catalog stable; current is a selection, not a sort key."""
    home = absolute(env.get("HOME", ""))
    directory = directory_path(default_pictures(env) if use_default else directory, home, use_default)
    current_path = image_path(current)
    inside = bool(directory and current_path and os.path.dirname(current_path) == directory
                  and "  " not in current_path)
    capacity = MAX_PATHS - int(bool(current_path and not inside))
    candidates = set()
    retained = set()
    if directory:
        try:
            fd = os.open(directory, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC)
            try:
                if directory == previous_directory:
                    for old in previous_paths[:MAX_PATHS]:
                        if not absolute(old) or os.path.dirname(os.path.normpath(old)) != directory:
                            continue
                        valid = image_path(old)
                        if valid and os.path.dirname(valid) == directory and "  " not in valid:
                            retained.add(valid)
                with os.scandir(fd) as stream:
                    for index, item in enumerate(stream):
                        if index >= MAX_ENTRIES:
                            break
                        path = os.path.join(directory, item.name)
                        if (not absolute(path) or "  " in path
                                or Path(item.name).suffix.lower() not in IMAGES):
                            continue
                        try:
                            if item.is_file(follow_symlinks=False) and os.access(item.name, os.R_OK, dir_fd=fd, follow_symlinks=False):
                                candidates.add(path)
                        except OSError:
                            continue
            finally:
                os.close(fd)
        except OSError:
            directory = ""
            inside = False
            capacity = MAX_PATHS - int(bool(current_path))
            candidates.clear()
            retained.clear()
    catalog = set(sorted(retained)[:capacity])
    if inside and current_path not in catalog:
        # An externally applied same-directory image beyond the cap must
        # become visible once, then remain part of this catalog.
        if len(catalog) >= capacity:
            catalog.remove(max(catalog))
        catalog.add(current_path)
    for path in sorted(candidates - catalog):
        if len(catalog) >= capacity:
            break
        catalog.add(path)
    paths = [current if path == current_path else path for path in sorted(catalog)]
    if current_path and not inside:
        paths.append(current)
    return directory, paths


def main():
    if not 4 <= len(sys.argv) <= 5 + MAX_PATHS or sys.argv[3] not in {"default", "configured"}:
        return 2
    previous_directory = sys.argv[4] if len(sys.argv) >= 5 else ""
    directory, paths = scan(sys.argv[1], sys.argv[2], sys.argv[3] == "default", os.environ,
                            previous_directory, sys.argv[5:])
    sys.stdout.buffer.write(("\0".join([directory, *paths]) + "\0").encode("utf-8"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
