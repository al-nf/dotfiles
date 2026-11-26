"""Preview or import GUI settings into the shared and host-specific Nix files."""

import argparse
import difflib
import json
import math
import os
from pathlib import Path
import socket
import subprocess
import tempfile

import json5

HOST_KEYS = {"ssh_connections", "file_scan_inclusions"}
FONT_REFERENCES = {
    ("ui_font_family",): "desktop.font.family",
    ("buffer_font_family",): "desktop.font.editorFamily",
    ("terminal", "font_family"): "desktop.font.family",
}


def nix_string(value):
    return json.dumps(value, ensure_ascii=False).replace("${", r"\${")


def to_nix(value, path=(), indent=0):
    if path in FONT_REFERENCES:
        return FONT_REFERENCES[path]
    pad, child_pad = " " * indent, " " * (indent + 2)
    if isinstance(value, dict):
        entries = [
            f"{child_pad}{nix_string(key)} = {to_nix(item, path + (key,), indent + 2)};"
            for key, item in sorted(value.items())
        ]
        return "{\n" + "\n".join(entries) + f"\n{pad}}}" if entries else "{ }"
    if isinstance(value, list):
        entries = [child_pad + to_nix(item, path + (str(i),), indent + 2)
                   for i, item in enumerate(value)]
        return "[\n" + "\n".join(entries) + f"\n{pad}]" if entries else "[ ]"
    if isinstance(value, str):
        return nix_string(value)
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)) and math.isfinite(value):
        return str(value)
    raise ValueError(f"Unsupported setting at {'.'.join(path)}: {value!r}")


def render(settings, shared=False):
    header = "# Managed by zed-sync; run it to review and import GUI changes.\n"
    if shared:
        header += "{ desktop }:\n"
    return header + to_nix(settings) + "\n"


def snapshots(settings, installed):
    settings = dict(settings)
    extensions = settings.setdefault("auto_install_extensions", {})
    if not isinstance(extensions, dict):
        raise ValueError("auto_install_extensions must be an object")
    for extension in installed:
        extensions.setdefault(extension, True)
    # Keep theme references even when font settings are removed in the GUI.
    settings.setdefault("ui_font_family", "")
    settings.setdefault("buffer_font_family", "")
    terminal = settings.setdefault("terminal", {})
    if not isinstance(terminal, dict):
        raise ValueError("terminal must be an object")
    terminal.setdefault("font_family", "")
    host = {key: settings.pop(key) for key in HOST_KEYS if key in settings}
    return settings, host


def atomic_write(path, content):
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent,
                                     delete=False) as output:
        temporary = Path(output.name)
        try:
            output.write(content)
            output.flush()
            os.fchmod(output.fileno(), 0o644)
            os.replace(temporary, path)
        finally:
            temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path.home() / ".dots")
    parser.add_argument("--host", choices=["babylon", "petra"],
                        default=socket.gethostname().split(".")[0])
    parser.add_argument("--config", type=Path, required=True)
    parser.add_argument("--extensions-index", type=Path, required=True)
    parser.add_argument("--desktop-font", required=True)
    parser.add_argument("--editor-font", required=True)
    parser.add_argument("--nixfmt", required=True)
    args = parser.parse_args()
    if args.host not in {"babylon", "petra"}:
        parser.error("unknown hostname; specify --host babylon or --host petra")
    try:
        shared_path = args.repo / "modules/programs/zed-settings.nix"
        host_path = args.repo / f"home/zed/{args.host}.nix"
        if not shared_path.is_file() or not host_path.is_file():
            raise ValueError("--repo must point to the dotfiles checkout with Zed sync configured")
        settings = json5.loads(args.config.read_text(encoding="utf-8"), allow_duplicate_keys=False)
        if not isinstance(settings, dict):
            raise ValueError("Zed settings must be an object")
        for path in FONT_REFERENCES:
            current = settings
            for key in path:
                current = current.get(key) if isinstance(current, dict) else None
            expected = args.editor_font if path == ("buffer_font_family",) else args.desktop_font
            if current is not None and current != expected:
                print(f"Keeping {'.'.join(path)} controlled by modules/theme.nix (GUI: {current!r}).")
        installed = {}
        if args.extensions_index.is_file():
            installed = json.loads(args.extensions_index.read_text(encoding="utf-8"))["extensions"]
        shared, host = snapshots(settings, installed)
        outputs = {
            path: subprocess.run([args.nixfmt], input=content, text=True,
                                 capture_output=True, check=True).stdout
            for path, content in {
                shared_path: render(shared, shared=True), host_path: render(host)
            }.items()
        }
        changes = {path: content for path, content in outputs.items()
                   if path.read_text(encoding="utf-8") != content}
        for path, content in changes.items():
            print("".join(difflib.unified_diff(
                path.read_text(encoding="utf-8").splitlines(keepends=True),
                content.splitlines(keepends=True),
                fromfile=str(path.relative_to(args.repo)),
                tofile=str(path.relative_to(args.repo)),
            )), end="")
        if not changes:
            print("Zed settings are already synced.")
            return
        while True:
            try:
                answer = input("Save these changes to Nix? [y/N] ").strip().lower()
            except (EOFError, KeyboardInterrupt):
                print()
                answer = "n"
            if answer in {"y", "yes"}:
                break
            if answer in {"", "n", "no"}:
                print("No files changed.")
                return
            print("Please enter y or n.")
        for path, content in changes.items():
            atomic_write(path, content)
        print("Saved Zed settings. Review with git diff before rebuilding.")
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"zed-sync: {error}\n")


if __name__ == "__main__":
    main()
