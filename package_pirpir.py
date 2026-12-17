"""Refresh build/Pirpir6 using local Godot 4.7.2 and the existing unsigned Pirpir5 runtimes."""
import os
import struct
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parent
game = root / "game"
base = root / "build/Pirpir5"
out = root / "build/Pirpir6"
out.mkdir(exist_ok=True)
godot = sys.argv[1] if len(sys.argv) > 1 else "godot"
if not subprocess.check_output([godot, "--version"], text=True).startswith("4.7.2."):
    raise RuntimeError("Use Godot 4.7.2 with the Pirpir5 runtimes")

with tempfile.TemporaryDirectory(dir=root / "build") as tmp:
    work = Path(tmp)
    # Recover the engine template without the previous game pack.
    exe = (base / "MinikDunya.exe").read_bytes()
    size, magic = struct.unpack_from("<Q4s", exe, len(exe)-12)
    offset = len(exe)-size-12
    assert magic == b"GDPC" and exe[offset:offset+4] == magic and offset > 0
    template = work / "windows.exe"
    template.write_bytes(exe[:offset])
    cfg = game / "export_presets.cfg"
    original = cfg.read_bytes()
    edited = original.replace(b'custom_features=""', b'custom_features="pirpir_playtest"')
    edited = edited.replace(b'[preset.2.options]', b'[preset.2.options]\ncustom_template/release="' + template.as_posix().encode() + b'"')
    try:
        cfg.write_bytes(edited)
        for action, preset, filename in [("--export-release", "Windows Desktop", "MinikDunya.exe"),
                                          ("--export-pack", "iOS", "MinikDunya.pck")]:
            subprocess.run([godot, "--headless", "--path", str(game), action, preset, str(work / filename)], check=True)
    finally:
        cfg.write_bytes(original)
    ipa = "MinikDunya-Pirpir-unsigned.ipa"
    pack = "Payload/MinikDunya.app/MinikDunya.pck"
    with zipfile.ZipFile(base / ipa) as src, zipfile.ZipFile(work / ipa, "w") as dst:
        assert pack in src.namelist()
        for info in src.infolist():
            data = (work / "MinikDunya.pck").read_bytes() if info.filename == pack else src.read(info)
            dst.writestr(info, data)
    with zipfile.ZipFile(work / ipa) as z:
        assert z.testzip() is None and z.read(pack).startswith(b"GDPC")
    for name in ["MinikDunya.exe", ipa]:
        os.replace(work / name, out / name)
        print(out / name)
