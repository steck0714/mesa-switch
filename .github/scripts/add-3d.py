import argparse
import re
import shutil
from pathlib import Path

VARIANTS = (
    ("display-3d", "tgd3d-windows-arm64", "TegraGpuD3DVk.dll", "3D"),
    ("display-d3d10", "d3d10umd-windows-arm64", "TegraGpuD3D.dll", "D3D10"),
)
ICD = "libvulkan_nouveau.dll"
MANIFEST = "nvk_windows_icd.json"
STUB = r'"%13%\tegragpuno3d.dll"'


def edit_once(text, pattern, replacement):
    text, count = re.subn(pattern, lambda m: replacement(m), text, flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"expected one match for {pattern!r}, found {count}")
    return text


def enable_3d(inf, umd, label):
    text = inf.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in text else "\n"
    files = (umd, ICD, MANIFEST)
    text = edit_once(text, r"^tegragpuno3d\.dll=1(?=\r?$)",
                     lambda m: nl.join([m[0], *(f"{f}=1" for f in files)]))
    text = edit_once(text, r"^tegragpuno3d\.dll(?=\r?$)",
                     lambda m: nl.join([m[0], *files]))
    d3d = rf'"%13%\{umd}"'
    text = edit_once(text, r"^HKR,,UserModeDriverName,[^\r\n]*",
                     lambda m: f"HKR,,UserModeDriverName,0x00010000,{STUB},{d3d},{d3d},{STUB}{nl}"
                               rf'HKR,,VulkanDriverName,0x00000000,"%13%\{MANIFEST}"')
    text = edit_once(text, r'^Device="([^"\r\n]*)"', lambda m: f'Device="{m[1]} {label}"')
    inf.write_bytes(text.encode("utf-8"))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    root = parser.parse_args().root
    kmd = root / "kmd-windows-arm64"
    for folder, artifact, umd, label in VARIANTS:
        sources = [root / artifact / umd,
                   root / "nvk-windows-arm64" / ICD,
                   root / "nvk-windows-arm64" / MANIFEST]
        for source in sources:
            if not source.is_file():
                raise SystemExit(f"missing {source}")
        for base in (kmd, kmd / "erista"):
            dest = base / folder / "tegragpurender"
            shutil.copytree(base / "display-and-probe" / "tegragpurender", dest)
            for source in sources:
                shutil.copyfile(source, dest / source.name)
            enable_3d(dest / "tegragpurender.inf", umd, label)
            print(f"{label} package: {dest}")


if __name__ == "__main__":
    main()
