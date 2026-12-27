import os
import plistlib
import struct
import sys
import zipfile


def main() -> int:
    ipa_path = sys.argv[1]
    output_dir = sys.argv[2]

    with zipfile.ZipFile(ipa_path) as archive:
        archive.extractall(output_dir)

    app_dir = os.path.join(output_dir, "Payload", "LiquidCam.app")
    with open(os.path.join(app_dir, "Info.plist"), "rb") as handle:
        info = plistlib.load(handle)

    keys = [
        "CFBundleIdentifier",
        "CFBundleDisplayName",
        "CFBundleShortVersionString",
        "CFBundleVersion",
        "MinimumOSVersion",
        "UIDeviceFamily",
        "DTPlatformName",
        "DTPlatformVersion",
        "DTSDKName",
        "NSCameraUsageDescription",
        "NSPhotoLibraryUsageDescription",
        "NSPhotoLibraryAddUsageDescription",
        "UISupportedInterfaceOrientations",
        "UIUserInterfaceStyle",
        "ITSAppUsesNonExemptEncryption",
    ]
    for key in keys:
        print(f"{key}={info.get(key)}")

    executable_path = os.path.join(app_dir, info["CFBundleExecutable"])
    with open(executable_path, "rb") as handle:
        header = handle.read(4096)

    magic = struct.unpack("<I", header[:4])[0]
    print(f"mach_magic=0x{magic:08x}")

    if magic in (0xFEEDFACF, 0xCFFAEDFE):
        cputype, cpusubtype, filetype, ncmds, _, _, _ = struct.unpack("<IIIIIII", header[4:32])
        print(f"thin_macho cputype={cputype} cpusubtype={cpusubtype} filetype={filetype} ncmds={ncmds}")
    elif magic == 0xBEBAFECA:
        fat_count = struct.unpack(">I", header[4:8])[0]
        print(f"fat_macho arches={fat_count}")
        for index in range(fat_count):
            offset = 8 + index * 20
            cputype, cpusubtype, _, size, _ = struct.unpack(">IIIII", header[offset : offset + 20])
            print(f"  arch cputype={cputype} cpusubtype={cpusubtype} size={size}")
    else:
        print(f"unrecognized_magic={header[:8].hex()}")

    print(f"executable_size={os.path.getsize(executable_path)}")
    print(f"ipa_size={os.path.getsize(ipa_path)}")
    print("bundle_files=")
    for name in sorted(os.listdir(app_dir)):
        full_path = os.path.join(app_dir, name)
        if os.path.isfile(full_path):
            print(f"  {name} ({os.path.getsize(full_path)} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
