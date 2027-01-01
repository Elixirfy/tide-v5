#!/usr/bin/env python3
"""Read or atomically save one strict bool in Quickshell's private shell state."""
import os
import secrets
import stat
import sys

NAME = "notification-preview"
VALUES = {b"true\n": "true", b"false\n": "false"}
DIR_FLAGS = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC


def open_directory(path):
    parts = path.split("/")
    if not path.startswith("/") or any(part in ("", ".", "..") for part in parts[1:]):
        raise ValueError("invalid directory")
    fd = os.open("/", DIR_FLAGS)
    try:
        for part in parts[1:]:
            next_fd = os.open(part, DIR_FLAGS, dir_fd=fd)
            os.close(fd)
            fd = next_fd
        info = os.fstat(fd)
        if info.st_uid != os.getuid() or info.st_mode & 0o022:
            raise PermissionError("state directory permissions")
        return fd
    except BaseException:
        os.close(fd)
        raise


def regular_owned(info):
    return (stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid()
            and info.st_nlink == 1 and not info.st_mode & 0o022)


def read_value(directory):
    try:
        fd = os.open(NAME, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC, dir_fd=directory)
    except FileNotFoundError:
        return "missing"
    try:
        info = os.fstat(fd)
        if not regular_owned(info) or info.st_size > 6:
            raise ValueError("invalid state file")
        return VALUES[os.read(fd, 7)]
    finally:
        os.close(fd)


def write_value(directory, value):
    payload = (value + "\n").encode("ascii")
    if payload not in VALUES:
        raise ValueError("invalid value")
    try:
        info = os.stat(NAME, dir_fd=directory, follow_symlinks=False)
        if not regular_owned(info):
            raise ValueError("invalid existing state file")
    except FileNotFoundError:
        pass
    temporary = "." + NAME + "." + secrets.token_hex(12)
    fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW | os.O_CLOEXEC,
                 0o600, dir_fd=directory)
    try:
        with os.fdopen(fd, "wb") as file:
            file.write(payload)
            file.flush()
            os.fsync(file.fileno())
        # Neither the destination nor any parent path is followed.
        os.replace(temporary, NAME, src_dir_fd=directory, dst_dir_fd=directory)
        os.fsync(directory)
        if read_value(directory) != value:
            raise ValueError("readback mismatch")
    finally:
        try:
            os.unlink(temporary, dir_fd=directory)
        except FileNotFoundError:
            pass


def main(args):
    if len(args) not in (2, 3):
        return 1
    directory = None
    try:
        directory = open_directory(args[0])
        if args[1] == "read" and len(args) == 2:
            print(read_value(directory))
        elif args[1] == "write" and len(args) == 3:
            write_value(directory, args[2])
            print("ok")
        else:
            return 1
        return 0
    except (OSError, ValueError, KeyError, UnicodeError):
        return 1
    finally:
        if directory is not None:
            os.close(directory)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
