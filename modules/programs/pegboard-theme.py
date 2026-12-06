"""Apply desktop accents to a Nanoleaf USB pegboard, then release the device.

The tested firmware retains its last frame without a streaming process. The
protocol is documented at https://nanoleaf.atlassian.net/wiki/spaces/nlapid/pages/2615574530
Actual color frames use GRB, as independently established by crescentro.se.
"""

import argparse
import ctypes as c
import fcntl
import json
import os
import sys
import tempfile
import time
from pathlib import Path


class Pegboard:
    def __init__(self, library):
        self.usb = c.CDLL(library)
        pointer = c.c_void_p
        signatures = {
            "init": ([c.POINTER(pointer)], c.c_int),
            "exit": ([pointer], None),
            "open_device_with_vid_pid": ([pointer, c.c_uint16, c.c_uint16], pointer),
            "close": ([pointer], None),
            "interrupt_transfer": (
                [pointer, c.c_ubyte, pointer, c.c_int, c.POINTER(c.c_int), c.c_uint],
                c.c_int,
            ),
            "error_name": ([c.c_int], c.c_char_p),
        }
        for name in (
            "kernel_driver_active",
            "detach_kernel_driver",
            "attach_kernel_driver",
            "claim_interface",
            "release_interface",
        ):
            signatures[name] = ([pointer, c.c_int], c.c_int)
        for name, (arguments, result) in signatures.items():
            function = getattr(self.usb, "libusb_" + name)
            function.argtypes = arguments
            function.restype = result
        self.context = pointer()
        self.handle = None
        self.detached = self.claimed = False
        self.deadline = time.monotonic() + 5

    def check(self, result):
        if result < 0:
            raise OSError(self.usb.libusb_error_name(result).decode())
        return result

    def __enter__(self):
        try:
            self.check(self.usb.libusb_init(c.byref(self.context)))
            self.handle = self.usb.libusb_open_device_with_vid_pid(
                self.context, 0x37FA, 0x8201
            )
            if not self.handle:
                raise PermissionError(
                    "Cannot open pegboard; install its udev rule and reconnect it"
                )
            active = self.check(self.usb.libusb_kernel_driver_active(self.handle, 0))
            if active:
                self.check(self.usb.libusb_detach_kernel_driver(self.handle, 0))
                self.detached = True
            self.check(self.usb.libusb_claim_interface(self.handle, 0))
            self.claimed = True
            return self
        except BaseException:
            self.__exit__(None, None, None)
            raise

    def __exit__(self, *_):
        if self.handle:
            if self.claimed:
                self.usb.libusb_release_interface(self.handle, 0)
            if self.detached:
                self.usb.libusb_attach_kernel_driver(self.handle, 0)
            self.usb.libusb_close(self.handle)
            self.handle = None
        if self.context:
            self.usb.libusb_exit(self.context)
            self.context = c.c_void_p()

    def transfer(self, endpoint, payload=None, timeout=500):
        remaining = int((self.deadline - time.monotonic()) * 1000)
        if remaining <= 0:
            raise TimeoutError("Pegboard operation exceeded five seconds")
        timeout = min(timeout, remaining)
        buffer = (
            c.create_string_buffer(payload, len(payload))
            if payload is not None
            else c.create_string_buffer(64)
        )
        transferred = c.c_int()
        result = self.usb.libusb_interrupt_transfer(
            self.handle, endpoint, buffer, len(buffer), c.byref(transferred), timeout
        )
        if result == -7 and payload is None:
            return None
        self.check(result)
        if payload is not None and transferred.value != len(payload):
            raise OSError("Short USB write")
        return buffer.raw[: transferred.value]

    def exchange(self, opcode, payload=b""):
        self.transfer(2, bytes([opcode]) + len(payload).to_bytes(2, "big") + payload)
        deadline = time.monotonic() + 1
        while time.monotonic() < deadline:
            reply = self.transfer(0x82, timeout=100)
            if not reply or reply[0] != opcode + 0x80:
                continue  # Button reports are unsolicited; keep reading for our ack.
            length = int.from_bytes(reply[1:3], "big")
            if len(reply) < 3 + length or length < 1:
                raise ValueError("Malformed pegboard response")
            result = reply[3 : 3 + length]
            if result[0] != 0:
                raise ValueError(f"Pegboard rejected command {opcode:02x}: {result[0]}")
            return result[1:]
        raise TimeoutError(f"No acknowledgement for pegboard command {opcode:02x}")

    def frame(self, colors):
        self.exchange(2, bytes(channel for r, g, b in colors for channel in (g, r, b)))


def discover(root=Path("/sys/bus/usb/devices")):
    matches = []
    for vendor in root.glob("*/idVendor"):
        device = vendor.parent
        try:
            if (
                vendor.read_text().strip() == "37fa"
                and (device / "idProduct").read_text().strip() == "8201"
            ):
                matches.append(device)
        except FileNotFoundError:
            continue
    if len(matches) > 1:
        raise ValueError(
            "Multiple pegboards connected; this helper currently supports one"
        )
    return matches[0] if matches else None


def rgb(color):
    if not isinstance(color, str) or len(color) != 7 or not color.startswith("#"):
        raise ValueError("Colors must be #rrggbb")
    result = bytes.fromhex(color[1:])
    if len(result) != 3:
        raise ValueError("Colors must be #rrggbb")
    return list(result)


def interpolate(start, end, fraction):
    return [
        [round(a + (b - a) * fraction) for a, b in zip(left, right)]
        for left, right in zip(start, end)
    ]


def make_frame(theme, settings, count):
    colors = [
        rgb(color) for color in theme.get("pegboardColors", theme["lightingColors"])
    ]
    if len(colors) != 2 or not 1 <= count <= 255:
        raise ValueError("Pegboard requires two accents and 1–255 LED zones")
    mode = settings.get("mode", "gradient")
    if mode not in ("solid", "gradient"):
        raise ValueError("Pegboard mode must be solid or gradient")
    layout = settings.get("layout", "perimeter")
    if layout not in ("perimeter", "strip"):
        raise ValueError("Pegboard layout must be perimeter or strip")
    brightness = settings["brightness"]
    budget = settings["powerBudget"]
    if not 0 <= brightness <= 1 or not 1 <= budget <= 255:
        raise ValueError("Invalid pegboard brightness or power budget")
    correction = rgb(settings["whitePoint"])
    frame = []
    for index in range(count):
        if mode == "solid":
            fraction = 0
        elif layout == "perimeter":
            # Physical checks: the sequence starts and ends at the bottom;
            # its middle is at the top. Give both sides the same vertical hue.
            fraction = min(index, count - 1 - index) / max(1, (count - 1) // 2)
        else:
            fraction = index / max(1, count - 1)
        color = interpolate([colors[0]], [colors[1]], fraction)[0]
        frame.append(
            [
                round(channel * brightness * white / 255)
                for channel, white in zip(color, correction)
            ]
        )
    mean = sum(map(sum, frame)) / (count * 3)
    if mean > budget:
        # Uniform scaling preserves hue and the relative gradient brightness.
        frame = [[int(channel * budget / mean) for channel in color] for color in frame]
    return frame


def atomic_json(path, data):
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w", dir=path.parent, delete=False
        ) as output:
            temporary = Path(output.name)
            json.dump(data, output)
        temporary.replace(path)
    finally:
        if temporary:
            temporary.unlink(missing_ok=True)


def apply(device, theme, settings, duration, cache_file, identity):
    if not 0 <= duration <= 2:
        raise ValueError("Pegboard transition duration must be 0–2 seconds")
    count_bytes = device.exchange(3)
    power = device.exchange(6)
    if len(count_bytes) != 1 or len(power) != 1:
        raise ValueError("Invalid zone-count or power response")
    target = make_frame(theme, settings, count_bytes[0])
    if not power[0]:
        print("Pegboard is switched off; preserving its power state")
        cache_file.unlink(missing_ok=True)
        return
    start = target
    try:
        cache = json.loads(cache_file.read_text())
        old = cache["frame"]
        if (
            cache["identity"] == identity
            and len(old) == len(target)
            and all(
                len(color) == 3
                and all(
                    type(channel) is int and 0 <= channel <= 255 for channel in color
                )
                for color in old
            )
        ):
            start = old
    except (OSError, ValueError, KeyError, TypeError):
        pass
    # Never reuse an uncertain starting frame after a partial/failed transition.
    cache_file.unlink(missing_ok=True)
    frames = max(1, round(duration * 30)) if start != target else 1
    started = time.monotonic()
    for frame in range(1, frames + 1):
        if frames > 1:
            time.sleep(max(0, started + duration * frame / frames - time.monotonic()))
        fraction = frame / frames
        fraction = fraction * fraction * (3 - 2 * fraction)
        device.frame(interpolate(start, target, fraction))
    atomic_json(cache_file, {"identity": identity, "frame": target})
    print(
        f"Pegboard: applied {theme['name']} ({len(target)} zones); USB released after transition"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("definitions", type=Path)
    parser.add_argument("action", choices=["set", "restore", "status"])
    parser.add_argument("name", nargs="?")
    parser.add_argument(
        "--theme-lock-held", action="store_true", help=argparse.SUPPRESS
    )
    args = parser.parse_args()
    if (args.action == "set") != (args.name is not None):
        parser.error("Only set requires a theme name")
    definitions = json.loads(args.definitions.read_text())
    state_dir = (
        Path(os.environ.get("XDG_STATE_HOME", str(Path.home() / ".local/state")))
        / "desktop-theme"
    )
    state_dir.mkdir(parents=True, exist_ok=True)
    # Serialize restore/hotplug with theme changes, including selection reads.
    with (state_dir / "lock").open("a") as theme_lock:
        if not args.theme_lock_held:
            fcntl.flock(theme_lock, fcntl.LOCK_EX)
        with (state_dir / "pegboard.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            path = discover()
            if path is None:
                print("Pegboard is not connected")
                return
            identity = [
                Path("/proc/sys/kernel/random/boot_id").read_text().strip(),
                path.name,
                (path / "busnum").read_text().strip(),
                (path / "devnum").read_text().strip(),
            ]
            with Pegboard(definitions["pegboardLibrary"]) as device:
                if args.action == "status":
                    info = {"path": str(path)}
                    for key, opcode in (
                        ("zones", 3),
                        ("power", 6),
                        ("brightness", 8),
                        ("firmware", 10),
                        ("model", 12),
                    ):
                        info[key] = device.exchange(opcode).hex()
                    print(json.dumps(info))
                    return
                current = state_dir / "current"
                selected = args.name or (
                    current.read_text().strip()
                    if current.exists()
                    else definitions["default"]
                )
                theme = next(
                    (
                        theme
                        for theme in definitions["themes"]
                        if theme["name"] == selected
                    ),
                    None,
                )
                if theme is None:
                    if args.action == "set":
                        raise ValueError(f"Unknown theme: {selected}")
                    theme = next(
                        theme
                        for theme in definitions["themes"]
                        if theme["name"] == definitions["default"]
                    )
                apply(
                    device,
                    theme,
                    definitions["pegboardLighting"],
                    definitions["rgbTransitionDuration"],
                    state_dir / "pegboard-frame.json",
                    identity,
                )


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, StopIteration) as error:
        print(f"Pegboard update failed: {error}", file=sys.stderr)
        sys.exit(1)
