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
OPENGL = "libgallium_wgl.dll"
STUB = r'"%13%\tegragpuno3d.dll"'
D3DUMD = "TegraGpuD3DVk.dll"
FORWARDED = {D3DUMD: "tgd3d-windows", ICD: "nvk-windows", OPENGL: "opengl-windows"}
X86_MANIFEST = "nvk_windows_icd.x86.json"


def suffixed(name, arch):
    stem, extension = name.rsplit(".", 1)
    return f"{stem}_{arch}.{extension}"


def edit_once(text, pattern, replacement):
    text, count = re.subn(pattern, lambda m: replacement(m), text, flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"expected one match for {pattern!r}, found {count}")
    return text


def enable_3d(inf, umd, label, opengl=False):
    text = inf.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in text else "\n"
    files = (*([umd] if umd else []), ICD, MANIFEST, *([OPENGL] if opengl else []))
    gl = (rf'{nl}HKR,,OpenGLDriverName,0x00000000,"%13%\{OPENGL}"'
          f"{nl}HKR,,OpenGLVersion,0x00010001,1{nl}HKR,,OpenGLFlags,0x00010001,1") if opengl else ""
    text = edit_once(text, r"^tegragpuno3d\.dll=1(?=\r?$)",
                     lambda m: nl.join([m[0], *(f"{f}=1" for f in files)]))
    text = edit_once(text, r"^tegragpuno3d\.dll(?=\r?$)",
                     lambda m: nl.join([m[0], *files]))
    d3d = rf'"%13%\{umd}"' if umd else STUB
    text = edit_once(text, r"^HKR,,UserModeDriverName,[^\r\n]*",
                     lambda m: f"HKR,,UserModeDriverName,0x00010000,{STUB},{d3d},{d3d},{STUB}{nl}"
                               rf'HKR,,VulkanDriverName,0x00000000,"%13%\{MANIFEST}"' + gl)
    text = edit_once(text, r'^Device="([^"\r\n]*)"', lambda m: f'Device="{m[1]} {label}"')
    inf.write_bytes(text.encode("utf-8"))


def assemble(root, stock, dest, artifact, umd, label, opengl=False):
    sources = [root / artifact / umd] if umd else []
    sources += [root / "nvk-windows-arm64" / ICD,
                root / "nvk-windows-arm64" / MANIFEST]
    if opengl:
        sources.append(root / "opengl-windows-arm64" / OPENGL)
    for source in sources:
        if not source.is_file():
            raise SystemExit(f"missing {source}")
    shutil.copytree(stock, dest)
    for source in sources:
        shutil.copyfile(source, dest / source.name)
    enable_3d(dest / "tegragpurender.inf", umd, label, opengl)
    print(f"{label} package: {dest}")


def add_emulation(root, dest):
    for name, artifact in FORWARDED.items():
        (dest / name).unlink()
        for arch, folder in (("a64", "arm64"), ("x64", "x64"), ("x86", "x86")):
            source = root / f"{artifact}-{folder}" / name
            if not source.is_file():
                raise SystemExit(f"missing {source}")
            shutil.copyfile(source, dest / suffixed(name, arch))
    manifest = (root / "nvk-windows-x86" / X86_MANIFEST).read_text()
    if ICD not in manifest:
        raise SystemExit(f"{ICD} not named in {X86_MANIFEST}")
    (dest / X86_MANIFEST).write_text(manifest.replace(ICD, suffixed(ICD, "x86")))

    inf = dest / "tegragpurender.inf"
    text = inf.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in text else "\n"
    extra = [suffixed(name, arch) for name in FORWARDED for arch in ("a64", "x64", "x86")]
    extra.append(X86_MANIFEST)
    text = edit_once(text, r"^tegragpuno3d\.dll=1(?=\r?$)",
                     lambda m: nl.join([m[0], *(f"{f}=1" for f in extra)]))
    text = edit_once(text, r"^tegragpuno3d\.dll(?=\r?$)",
                     lambda m: nl.join([m[0], *extra]))
    d3d = rf'"%13%\{suffixed(D3DUMD, "x86")}"'
    text = edit_once(text, r"^HKR,,VulkanDriverName,[^\r\n]*", lambda m: nl.join([
        m[0],
        f"HKR,,UserModeDriverNameWow,0x00010000,{STUB},{d3d},{d3d},{STUB}",
        rf'HKR,,VulkanDriverNameWow,0x00000000,"%13%\{X86_MANIFEST}"',
        rf'HKR,,OpenGLDriverNameWow,0x00000000,"%13%\{suffixed(OPENGL, "x86")}"',
        "HKR,,OpenGLVersionWow,0x00010001,1",
        "HKR,,OpenGLFlagsWow,0x00010001,1"]))
    inf.write_bytes(text.encode("utf-8"))


def add_loader(root, dest):
    dest.mkdir()
    for arch, folder in (("a64", "arm64"), ("x64", "x64"), ("x86", "x86")):
        shutil.copyfile(root / f"opengl-windows-{folder}" / "vulkan-1.dll",
                        dest / suffixed("vulkan-1.dll", arch))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--erista-package", type=Path)
    args = parser.parse_args()
    root = args.root
    kmd = root / "kmd-windows-arm64"
    if args.erista_package:
        out = args.erista_package
        for folder, artifact, umd, label in (("nvk", None, None, "NVK"),
                                             ("d3d10", *VARIANTS[1][1:]),
                                             ("tgd3d", *VARIANTS[0][1:])):
            assemble(root, kmd / "tegragpurender", out / folder, artifact, umd, label)
        assemble(root, kmd / "tegragpurender", out / "all", *VARIANTS[0][1:3], "3D+GL", True)
        add_emulation(root, out / "all")
        add_loader(root, out / "loader")
        shutil.copyfile(root / "tgd3d-windows-arm64" / "tgd3d-runtime-check.exe",
                        out / "tgd3d-runtime-check.exe")
        assemble(root, kmd / "headless" / "tegragpurender", out / "headless", None, None, "NVK headless")
        for source, name in (("erista-install.cmd", "install.cmd"),
                             ("erista-guard.ps1", "guard.ps1"),
                             ("erista-confirm.cmd", "confirm.cmd"),
                             ("erista-diagnose.cmd", "diagnose.cmd")):
            script = Path(__file__).with_name(source).read_text().splitlines()
            (out / name).write_bytes(("\r\n".join(script) + "\r\n").encode("utf-8"))
        return
    for folder, artifact, umd, label in VARIANTS:
        for base in (kmd, kmd / "erista"):
            assemble(root, base / "display-and-probe" / "tegragpurender",
                     base / folder / "tegragpurender", artifact, umd, label)


if __name__ == "__main__":
    main()
