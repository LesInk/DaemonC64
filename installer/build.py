"""Build the game, native Windows launcher and online Inno Setup package."""
import argparse
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
STAGE = ROOT / "build" / "installer"
sys.path.insert(0, str(ROOT / "tools"))
from cavern_art import CINDERMAW


def inno_compiler():
    if shutil.which("ISCC.exe"):
        return Path(shutil.which("ISCC.exe"))
    for folder in (STAGE / "tools", Path(os.environ["LOCALAPPDATA"]) / "Programs",
                   Path(os.environ["ProgramFiles"]), Path(os.environ["ProgramFiles(x86)"])):
        candidate = folder / "Inno Setup 7" / "ISCC.exe"
        if candidate.is_file():
            return candidate
    raise SystemExit("Install Inno Setup 7 or supply --iscc PATH.")


def msvc_environment():
    # Use the x64 Visual Studio environment only for this build process.
    if os.environ.get("VSCMD_ARG_TGT_ARCH") == "x64":
        return os.environ.copy()
    finder = Path(os.environ["ProgramFiles(x86)"]) / "Microsoft Visual Studio/Installer/vswhere.exe"
    if not finder.is_file():
        raise SystemExit("Install Visual Studio C++ Build Tools and the Windows SDK.")
    folder = subprocess.check_output(
        [finder, "-latest", "-products", "*", "-requires",
         "Microsoft.VisualStudio.Component.VC.Tools.x86.x64", "-property", "installationPath",
         "-utf8"], encoding="utf-8").strip()
    if not folder:
        raise SystemExit("Visual Studio x64 C++ tools were not found.")
    batch = Path(folder) / "VC/Auxiliary/Build/vcvars64.bat"
    lines = subprocess.check_output(
        f'cmd.exe /d /u /s /c ""{batch}" >nul && set"', encoding="utf-16-le")
    return dict(line.split("=", 1) for line in lines.splitlines() if line.find("=") > 0)


def make_icon(stage):
    # Reassemble the game's sixteen 8x8 glyphs in screen order. Integer
    # scaling keeps the C64 pixels crisp at the larger Windows icon sizes.
    image = Image.new("RGBA", (32, 32), "#200f18")
    for index, tile in enumerate(CINDERMAW):
        for row, bits in enumerate(tile):
            for column in range(8):
                if bits & (128 >> column):
                    x, y = index % 4 * 8 + column, index // 4 * 8 + row
                    image.putpixel((x, y), (255, 91, 52, 255))
    sizes = [(n, n) for n in (16, 32, 48, 64, 128, 256)]
    icons = [image.resize(size, Image.Resampling.NEAREST) for size in sizes]
    icons[-1].save(stage / "DaemonC64.ico", sizes=sizes, append_images=icons[:-1],
                   bitmap_format="bmp")
    (stage / "game.rc").write_text('1 ICON "DaemonC64.ico"\n', encoding="ascii")


def compile_installer(iscc, stage, thumbprint, test):
    args = [iscc, f"-DStage={stage}"]
    if thumbprint:
        # /sha1 selects a certificate by its Windows store ID. The file
        # digest and RFC 3161 timestamp both use SHA-256.
        tool = shutil.which("signtool.exe")
        if not tool:
            raise SystemExit("Install SignTool from the Windows SDK to sign this build.")
        sign = f"$q{tool}$q sign /fd SHA256 /sha1 {thumbprint} /d DaemonC64"
        if test:
            args.append("-DTestSignature")
        else:
            sign += " /tr http://timestamp.digicert.com /td SHA256"
        args.extend(["-DSignBuild", "-ni", f"-Sdaemon={sign} $f"])
    # Keep the last successful package intact if signing or verification fails.
    with TemporaryDirectory(dir=stage) as output:
        subprocess.run([*args, "-O" + output, HERE / "DaemonC64.iss"], cwd=ROOT, check=True)
        setup, = Path(output).glob("DaemonC64-v*-Setup.exe")
        if thumbprint and not test:
            for exe in (stage / "DaemonC64.exe", setup):
                subprocess.run([tool, "verify", "/pa", "/tw", exe], check=True)
        print("Installer:", setup.replace(stage / setup.name))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--iscc", type=Path, help="Path to Inno Setup 7 ISCC.exe")
    parser.add_argument("--acme", type=Path, help="ACME assembler, same default as tools/stress.py")
    signing = parser.add_mutually_exclusive_group()
    signing.add_argument("--sign", metavar="THUMBPRINT", help="Sign and timestamp with a Windows certificate")
    signing.add_argument("--test-cert", metavar="THUMBPRINT", help="Separate local test build, no timestamp or trust check")
    args = parser.parse_args()
    thumbprint = args.sign if args.sign is not None else args.test_cert
    if thumbprint is not None and not re.fullmatch(r"[0-9A-Fa-f]{40}", thumbprint):
        parser.error("Expected a 40-digit hexadecimal Windows certificate thumbprint.")
    stage = STAGE
    if thumbprint:
        stage /= "test-signed" if args.test_cert else "signed"
    iscc = args.iscc or inno_compiler()
    # Windows resolves executable names from the parent process PATH.
    os.environ.update(msvc_environment())
    stage.mkdir(parents=True, exist_ok=True)

    command = [sys.executable, "tools/stress.py", "--tier", "dungeon", "--play",
               "--build-only", "--model", "ntsc", "--output", stage]
    if args.acme:
        command.extend(["--acme", args.acme])
    subprocess.run(command, cwd=ROOT, check=True)
    make_icon(stage)
    subprocess.run(["rc.exe", "/nologo", "game.rc"], cwd=stage, check=True)
    subprocess.run(["cl.exe", "/nologo", "/std:c++17", "/EHsc", "/MT", "/O1", "/W4", "/WX",
                    "/DUNICODE", "/D_UNICODE", HERE / "launcher.cpp", "game.res",
                    "user32.lib", "shell32.lib", "ole32.lib", "/Fe:DaemonC64.exe",
                    "/link", "/SUBSYSTEM:WINDOWS", "/MANIFESTUAC:level='asInvoker' uiAccess='false'"],
                   cwd=stage, check=True)
    compile_installer(iscc, stage, thumbprint, bool(args.test_cert))


if __name__ == "__main__":
    main()
