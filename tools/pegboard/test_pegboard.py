"""USB-free regression checks for one-shot pegboard theme application."""

import importlib.util
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

spec = importlib.util.spec_from_file_location(
    "pegboard",
    Path(__file__).resolve().parents[2] / "modules/programs/pegboard-theme.py",
)
pegboard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pegboard)

SETTINGS = {
    "mode": "gradient",
    "brightness": 0.5,
    "whitePoint": "#ffffff",
    "powerBudget": 110,
}
THEME = {"name": "test", "lightingColors": ["#ff0000", "#0000ff"]}


class Device:
    def __init__(self, on=True):
        self.on = on
        self.frames = []

    def exchange(self, opcode):
        return bytes([64 if opcode == 3 else int(self.on)])

    def frame(self, colors):
        self.frames.append(colors)


class PegboardTests(unittest.TestCase):
    def test_gradient_preserves_endpoints_and_applies_independent_calibration(self):
        frame = pegboard.make_frame(THEME, SETTINGS, 64)
        self.assertEqual(frame[0], [128, 0, 0])
        self.assertEqual(frame[31], [0, 0, 128])
        self.assertEqual(frame[-1], frame[0])
        self.assertEqual(frame, frame[::-1])
        self.assertEqual(len(frame), 64)
        calibrated = pegboard.make_frame(
            THEME, SETTINGS | {"whitePoint": "#80ffff"}, 64
        )
        self.assertEqual(calibrated[0], [64, 0, 0])
        self.assertEqual(calibrated[31], frame[31])

    def test_strip_layout_keeps_linear_wiring_order(self):
        frame = pegboard.make_frame(THEME, SETTINGS | {"layout": "strip"}, 64)
        self.assertEqual(frame[0], [128, 0, 0])
        self.assertEqual(frame[-1], [0, 0, 128])

    def test_bright_frames_are_scaled_uniformly_to_budget(self):
        frame = pegboard.make_frame(
            THEME | {"lightingColors": ["#ffffff", "#808080"]},
            SETTINGS | {"brightness": 1, "powerBudget": 80},
            64,
        )
        self.assertLessEqual(sum(map(sum, frame)) / 192, 80)
        self.assertTrue(all(r == g == b for r, g, b in frame))
        self.assertGreater(frame[0][0], frame[31][0])

    def test_exchange_reads_past_button_report_and_checks_error_code(self):
        device = pegboard.Pegboard.__new__(pegboard.Pegboard)
        device.transfer = Mock(
            side_effect=[None, bytes.fromhex("8500020101"), bytes.fromhex("82000100")]
        )
        self.assertEqual(device.exchange(2, b"abc"), b"")
        device.transfer.assert_any_call(2, b"\x02\x00\x03abc")
        device.transfer = Mock(side_effect=[None, bytes.fromhex("82000101")])
        with self.assertRaisesRegex(ValueError, "rejected"):
            device.exchange(2)

    def test_color_frame_uses_grb(self):
        device = pegboard.Pegboard.__new__(pegboard.Pegboard)
        device.exchange = Mock()
        device.frame([[1, 2, 3], [4, 5, 6]])
        device.exchange.assert_called_once_with(2, bytes([2, 1, 3, 5, 4, 6]))

    def test_cleanup_reattaches_kernel_even_when_claim_fails(self):
        device = pegboard.Pegboard.__new__(pegboard.Pegboard)
        device.context = Mock()
        device.handle = None
        device.detached = device.claimed = False
        device.usb = Mock()
        device.usb.libusb_init.return_value = 0
        device.usb.libusb_open_device_with_vid_pid.return_value = 42
        device.usb.libusb_kernel_driver_active.return_value = 1
        device.usb.libusb_detach_kernel_driver.return_value = 0
        device.usb.libusb_claim_interface.return_value = -6
        device.usb.libusb_error_name.return_value = b"BUSY"
        with patch.object(pegboard.c, "byref"), self.assertRaises(OSError):
            device.__enter__()
        device.usb.libusb_attach_kernel_driver.assert_called_once_with(42, 0)
        device.usb.libusb_close.assert_called_once_with(42)
        device.usb.libusb_release_interface.assert_not_called()

    def test_static_apply_exits_after_one_frame_and_preserves_off(self):
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory) / "frame.json"
            device = Device()
            pegboard.apply(
                device, THEME, SETTINGS, 0.4, cache, ["boot", "port", "1", "12"]
            )
            self.assertEqual(len(device.frames), 1)
            self.assertEqual(json.loads(cache.read_text())["frame"], device.frames[-1])
            off = Device(on=False)
            pegboard.apply(
                off, THEME, SETTINGS, 0.4, cache, ["boot", "port", "1", "12"]
            )
            self.assertEqual(off.frames, [])
            self.assertFalse(cache.exists())

    def test_transition_reaches_target_and_invalidates_cache_after_usb_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory) / "frame.json"
            identity = ["boot", "port", "1", "12"]
            first = Device()
            pegboard.apply(first, THEME, SETTINGS, 0.4, cache, identity)
            new_theme = THEME | {"lightingColors": ["#00ff00", "#ffff00"]}
            second = Device()
            with patch.object(pegboard.time, "sleep"):
                pegboard.apply(second, new_theme, SETTINGS, 0.4, cache, identity)
            self.assertEqual(len(second.frames), 12)
            self.assertNotEqual(second.frames[0], first.frames[-1])
            self.assertEqual(
                second.frames[-1], pegboard.make_frame(new_theme, SETTINGS, 64)
            )
            broken = Device()
            broken.frame = Mock(side_effect=OSError("unplugged"))
            with self.assertRaises(OSError), patch.object(pegboard.time, "sleep"):
                pegboard.apply(broken, THEME, SETTINGS, 0.4, cache, identity)
            self.assertFalse(cache.exists())

    def test_reconnect_does_not_fade_from_an_unverified_cached_frame(self):
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory) / "frame.json"
            pegboard.apply(
                Device(), THEME, SETTINGS, 0.4, cache, ["boot", "port", "1", "12"]
            )
            device = Device()
            pegboard.apply(
                device,
                THEME | {"lightingColors": ["#00ff00", "#ffff00"]},
                SETTINGS,
                0.4,
                cache,
                ["boot", "port", "1", "13"],
            )
            self.assertEqual(len(device.frames), 1)


if __name__ == "__main__":
    unittest.main()
