#!/usr/bin/env python3
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "services"))
from wallpaper_scan import MAX_PATHS, scan, default_pictures


class WallpaperScanTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.home = self.root / "home"
        self.home.mkdir()
        self.config = self.home / ".config"
        self.config.mkdir()
        self.pictures = self.home / "Pictures"
        self.pictures.mkdir()
        self.env = {"HOME": str(self.home), "XDG_CONFIG_HOME": str(self.config)}

    def image(self, parent, name):
        path = parent / name
        path.touch()
        return str(path)

    def scan(self, current="", directory="", fallback=True, previous=("", ())):
        return scan(directory, current, fallback, self.env, *previous)

    def config_pictures(self, value):
        (self.config / "user-dirs.dirs").write_text(f'XDG_PICTURES_DIR="{value}"\n')

    def test_missing_native_dir_uses_pictures_path_order(self):
        current = self.image(self.pictures, "b.jpg")
        one = self.image(self.pictures, "a.png")
        two = self.image(self.pictures, "c.JPEG")
        self.image(self.pictures, "not-image.txt")
        nested = self.pictures / "nested"; nested.mkdir()
        self.image(nested, "private.png")
        self.assertEqual(self.scan(current), (str(self.pictures), [one, current, two]))

    def test_xdg_env_precedes_user_dirs(self):
        configured = self.home / "Configured"; configured.mkdir()
        self.config_pictures("$HOME/Configured")
        self.image(configured, "ignored.png")
        alternate = self.home / "Env Space"; alternate.mkdir()
        selected = self.image(alternate, "selected.webp")
        self.env["XDG_PICTURES_DIR"] = "${HOME}/Env Space"
        self.assertEqual(self.scan(), (str(alternate), [selected]))

    def test_user_dirs_unicode_and_spaces(self):
        folder = self.home / "Hình nền"; folder.mkdir()
        chosen = self.image(folder, "ảnh đẹp.jpg")
        self.config_pictures("$HOME/Hình nền")
        self.assertEqual(self.scan(), (str(folder), [chosen]))

    def test_bad_env_and_command_text_not_executed(self):
        selected = self.image(self.pictures, "one.png")
        marker = self.home / "marker"
        self.env["XDG_PICTURES_DIR"] = f"$(touch {marker})"
        self.assertEqual(self.scan(), (str(self.pictures), [selected]))
        self.assertFalse(marker.exists())
        self.env["XDG_PICTURES_DIR"] = "$MISSING/Pictures"
        self.assertEqual(default_pictures(self.env), str(self.pictures))

    def test_empty_current_and_current_outside_do_not_guess_parent(self):
        selected = self.image(self.pictures, "one.png")
        other = self.home / "Downloads"; other.mkdir()
        current = self.image(other, "current.jpg")
        self.image(other, "private.png")
        self.assertEqual(self.scan(), (str(self.pictures), [selected]))
        self.assertEqual(self.scan(current), (str(self.pictures), [selected, current]))

    def test_configured_directory_authority_and_invalid_no_fallback(self):
        configured = self.root / "explicit"; configured.mkdir()
        current = self.image(self.pictures, "current.png")
        self.image(self.pictures, "not-scanned.png")
        chosen = self.image(configured, "selected.jpg")
        self.assertEqual(self.scan(current, str(configured), False), (str(configured), [chosen, current]))
        self.assertEqual(self.scan(current, str(configured / "missing"), False), ("", [current]))

    def test_root_home_and_ancestors_blocked(self):
        self.image(self.home, "private.png")
        for path in ("/", str(self.home), str(self.root)):
            with self.subTest(path=path):
                self.assertEqual(self.scan(directory=path, fallback=False), ("", []))
                self.env["XDG_PICTURES_DIR"] = path
                self.assertEqual(self.scan(), ("", []))

    def test_default_user_dirs_disabled_does_not_scan_home(self):
        self.config_pictures("$HOME/")
        self.image(self.home, "private.png")
        self.assertEqual(self.scan(), ("", []))

    def test_symlink_dirs_and_images_rejected(self):
        outside = self.root / "outside"; outside.mkdir()
        private = self.image(outside, "private.png")
        allowed = self.image(self.pictures, "allowed.jpg")
        (self.pictures / "escape.png").symlink_to(private)
        alias = self.home / "alias"; alias.symlink_to(outside, target_is_directory=True)
        self.assertEqual(self.scan(current=str(alias / "private.png")), (str(self.pictures), [allowed]))
        self.assertEqual(self.scan(directory=str(alias), fallback=False), ("", []))
        self.env["XDG_PICTURES_DIR"] = str(alias)
        self.assertEqual(self.scan(), ("", []))

    def test_unsafe_user_dirs_file_not_read(self):
        target = self.root / "outside-config"
        target.write_text('XDG_PICTURES_DIR="/tmp"\n')
        links = self.config / "user-dirs.dirs"
        links.symlink_to(target)
        self.assertEqual(self.scan(), ("", []))
        links.unlink()
        os.mkfifo(links)
        self.assertEqual(self.scan(), ("", []))

    def test_limit_sorted_and_control_paths(self):
        current = self.image(self.pictures, "current.jpg")
        self.image(self.pictures, "bad\\name\n.jpg")
        self.image(self.pictures, "two  spaces.jpg")
        for n in range(60):
            self.image(self.pictures, f"{n:02}.jpg")
        directory, paths = self.scan(current)
        self.assertEqual(directory, str(self.pictures))
        self.assertEqual(len(paths), MAX_PATHS)
        self.assertIn(current, paths)
        self.assertEqual(paths, sorted(paths))
        self.assertTrue(all("\n" not in path and "  " not in path for path in paths))

    def test_far_apart_current_switches_do_not_reorder_qmr7or(self):
        paths = [self.image(self.pictures, name) for name in
                 ("z.jpg", "qmr7or.jpg", "a.jpg", "m.jpg", "b.png")]
        stable = sorted(paths)
        previous = ("", ())
        for current in (paths[1], paths[0], paths[2], paths[3], paths[1], paths[4]):
            previous = self.scan(current=current, previous=previous)
            self.assertEqual(previous, (str(self.pictures), stable))

    def test_cap_catalog_keeps_initial_out_of_cap_current_after_apply(self):
        paths = [self.image(self.pictures, f"{n:02}.jpg") for n in reversed(range(60))]
        exceptional = paths[0]
        previous = self.scan(current=exceptional)
        stable = sorted(sorted(paths)[:MAX_PATHS - 1] + [exceptional])
        self.assertEqual(previous, (str(self.pictures), stable))
        for current in (stable[0], stable[-2], stable[-1], stable[10], stable[0]):
            previous = self.scan(current=current, previous=previous)
            self.assertEqual(previous, (str(self.pictures), stable))
        # A new externally applied, out-of-catalog current is admitted once,
        # then remains when an ordinary listed wallpaper is applied.
        external = paths[1]
        previous = self.scan(current=external, previous=previous)
        self.assertIn(external, previous[1])
        changed = previous[1]
        self.assertEqual(self.scan(current=changed[0], previous=previous),
                         (str(self.pictures), changed))

    def test_new_removed_and_symlink_paths_reconciled_deterministically(self):
        a, b, c = [self.image(self.pictures, name) for name in ("a.jpg", "b.jpg", "c.jpg")]
        previous = self.scan(current=b)
        self.assertEqual(previous[1], [a, b, c])
        Path(a).unlink()
        Path(c).unlink()
        external = self.image(self.root, "outside.jpg")
        Path(c).symlink_to(external)
        d = self.image(self.pictures, "d.png")
        first = self.image(self.pictures, "00.png")
        previous = self.scan(current=b, previous=previous)
        self.assertEqual(previous, (str(self.pictures), [first, b, d]))
        self.assertEqual(self.scan(current=d, previous=previous), previous)

    def test_prior_catalog_never_crosses_effective_directory(self):
        inside = self.image(self.pictures, "live.jpg")
        outside_dir = self.home / "Other"; outside_dir.mkdir()
        outside = self.image(outside_dir, "old.jpg")
        previous = (str(outside_dir), [outside])
        self.assertEqual(self.scan(current=inside, previous=previous),
                         (str(self.pictures), [inside]))
        # Same claimed directory with an unrelated retained path is rejected.
        self.assertEqual(self.scan(current=inside, previous=(str(self.pictures), [outside])),
                         (str(self.pictures), [inside]))

    def test_external_current_tail_does_not_permute_directory(self):
        a, b, c = [self.image(self.pictures, name) for name in ("a.jpg", "b.jpg", "c.jpg")]
        external = self.image(self.root, "old.jpg")
        previous = self.scan(current=external)
        self.assertEqual(previous, (str(self.pictures), [a, b, c, external]))
        self.assertEqual(self.scan(current=b, previous=previous),
                         (str(self.pictures), [a, b, c]))

    def test_entry_scan_limit_even_without_images(self):
        for n in range(20):
            self.image(self.pictures, f"{n}.txt")
        with patch("wallpaper_scan.MAX_ENTRIES", 3):
            self.assertEqual(self.scan(), (str(self.pictures), []))


if __name__ == "__main__":
    unittest.main(verbosity=2)
