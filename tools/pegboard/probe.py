"""Send a dim test frame, then stop writes to test offline retention.

Uses libusb directly; run outside the agent sandbox with access to /dev/bus/usb.
Does not change brightness, power, firmware, or saved scenes.
"""

import argparse
import ctypes as c
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--library", required=True)
    parser.add_argument("--hold", type=float, default=30)
    args = parser.parse_args()
    usb = c.CDLL(args.library)
    ptr = c.c_void_p
    usb.libusb_init.argtypes = [c.POINTER(ptr)]
    usb.libusb_open_device_with_vid_pid.argtypes = [ptr, c.c_uint16, c.c_uint16]
    usb.libusb_open_device_with_vid_pid.restype = ptr
    for name in (
        "kernel_driver_active",
        "detach_kernel_driver",
        "attach_kernel_driver",
        "claim_interface",
        "release_interface",
    ):
        getattr(usb, "libusb_" + name).argtypes = [ptr, c.c_int]
    usb.libusb_interrupt_transfer.argtypes = [
        ptr,
        c.c_ubyte,
        ptr,
        c.c_int,
        c.POINTER(c.c_int),
        c.c_uint,
    ]
    usb.libusb_close.argtypes = [ptr]
    usb.libusb_exit.argtypes = [ptr]
    context = ptr()
    if usb.libusb_init(c.byref(context)):
        raise RuntimeError("libusb initialization failed")
    handle = usb.libusb_open_device_with_vid_pid(context, 0x37FA, 0x8201)
    if not handle:
        usb.libusb_exit(context)
        raise RuntimeError("Cannot open 37fa:8201; check USB permissions")
    detached = claimed = False

    def transfer(endpoint, payload=None, timeout=500):
        buf = (
            c.create_string_buffer(payload, len(payload))
            if payload is not None
            else c.create_string_buffer(64)
        )
        transferred = c.c_int()
        result = usb.libusb_interrupt_transfer(
            handle, endpoint, buf, len(buf), c.byref(transferred), timeout
        )
        if result == -7 and payload is None:
            return None
        if result:
            raise RuntimeError(f"USB transfer failed: {result}")
        if payload is not None and transferred.value != len(payload):
            raise RuntimeError("Short USB write")
        return buf.raw[: transferred.value]

    def exchange(opcode, payload=b""):
        transfer(2, bytes([opcode]) + len(payload).to_bytes(2, "big") + payload)
        deadline = time.monotonic() + 1
        while time.monotonic() < deadline:
            reply = transfer(0x82, timeout=100)
            if reply and reply[0] == opcode + 0x80:
                length = int.from_bytes(reply[1:3], "big")
                print(
                    f"opcode={opcode:02x} response={reply[: 3 + length].hex()}",
                    flush=True,
                )
                return reply[3 : 3 + length]
        raise TimeoutError("No matching USB response")

    try:
        if usb.libusb_kernel_driver_active(handle, 0) == 1:
            if usb.libusb_detach_kernel_driver(handle, 0):
                raise RuntimeError("Cannot detach HID driver; check permissions")
            detached = True
        if usb.libusb_claim_interface(handle, 0):
            raise RuntimeError("Cannot claim lighting interface")
        claimed = True
        for opcode in (0x03, 0x06, 0x08, 0x0A, 0x0C):
            exchange(opcode)
        # GRB: dim red, deliberately distinct from the built-in color cycle.
        for _ in range(5):
            exchange(2, bytes([4, 48, 2]) * 64)
            time.sleep(0.03)
        print(
            f"STOPPED FRAME WRITES: observe whether dim red persists for {args.hold:g}s",
            flush=True,
        )
        deadline = time.monotonic() + args.hold
        while time.monotonic() < deadline:
            event = transfer(0x82, timeout=250)
            if event:
                print("unsolicited=" + event.hex(), flush=True)
        print(
            "Retention interval finished; releasing lighting interface without another frame",
            flush=True,
        )
    finally:
        if claimed:
            usb.libusb_release_interface(handle, 0)
        if detached:
            usb.libusb_attach_kernel_driver(handle, 0)
        usb.libusb_close(handle)
        usb.libusb_exit(context)


if __name__ == "__main__":
    main()
