import os
import re
import shutil
import struct
import zlib

def patch_gradle():
    candidates = [
        "android/app/build.gradle.kts",
        "android/app/build.gradle",
    ]
    for path in candidates:
        if not os.path.exists(path):
            continue
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()

        # Ensure minSdk is at least 23 for modern webview / audio_service / google_sign_in
        content = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 23", content)
        content = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 23", content)

        # Ensure multiDexEnabled is enabled if groovy
        if path.endswith(".gradle") and "multiDexEnabled" not in content:
            content = content.replace("defaultConfig {", "defaultConfig {\n        multiDexEnabled true")

        # Configure permanent release signing when android/key.properties is provided via CI secrets
        if os.path.exists("android/key.properties"):
            if path.endswith(".kts") and "keystoreProperties" not in content:
                header = (
                    'import java.util.Properties\n'
                    'import java.io.FileInputStream\n\n'
                    'val keystoreProperties = Properties()\n'
                    'val keystorePropertiesFile = rootProject.file("key.properties")\n'
                    'if (keystorePropertiesFile.exists()) {\n'
                    '    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n'
                    '}\n\n'
                )
                content = header + content
                signing_block = (
                    '    signingConfigs {\n'
                    '        create("release") {\n'
                    '            keyAlias = keystoreProperties.getProperty("keyAlias")\n'
                    '            keyPassword = keystoreProperties.getProperty("keyPassword")\n'
                    '            storeFile = file(keystoreProperties.getProperty("storeFile"))\n'
                    '            storePassword = keystoreProperties.getProperty("storePassword")\n'
                    '        }\n'
                    '    }\n\n'
                    '    buildTypes {'
                )
                content = content.replace("    buildTypes {", signing_block, 1)
                content = re.sub(
                    r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
                    'signingConfig = signingConfigs.getByName("release")',
                    content,
                )
                print(f"Configured release signing in {path}")
            elif path.endswith(".gradle") and "keystoreProperties" not in content:
                header = (
                    "def keystoreProperties = new Properties()\n"
                    "def keystorePropertiesFile = rootProject.file('key.properties')\n"
                    "if (keystorePropertiesFile.exists()) {\n"
                    "    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))\n"
                    "}\n\n"
                )
                content = header + content
                signing_block = (
                    "    signingConfigs {\n"
                    "        release {\n"
                    "            keyAlias keystoreProperties['keyAlias']\n"
                    "            keyPassword keystoreProperties['keyPassword']\n"
                    "            storeFile file(keystoreProperties['storeFile'])\n"
                    "            storePassword keystoreProperties['storePassword']\n"
                    "        }\n"
                    "    }\n\n"
                    "    buildTypes {"
                )
                content = content.replace("    buildTypes {", signing_block, 1)
                content = content.replace(
                    "signingConfig = signingConfigs.debug",
                    "signingConfig = signingConfigs.release",
                ).replace(
                    "signingConfig signingConfigs.debug",
                    "signingConfig signingConfigs.release",
                )
                print(f"Configured release signing in {path}")

        with open(path, "w", encoding="utf-8") as f:
            f.write(content)
        print(f"Patched {path}")

    # Bump Kotlin Gradle Plugin to 2.1.0 for audio_session 0.2.4+ compilerOptions compatibility
    for s_path in ["android/settings.gradle.kts", "android/settings.gradle"]:
        if not os.path.exists(s_path):
            continue
        with open(s_path, "r", encoding="utf-8") as f:
            s_content = f.read()
        s_content_new = re.sub(
            r"""(id\s*\(?["']org\.jetbrains\.kotlin\.android["']\)?\s+version\s+["'])[^"']+(["'])""",
            r"\g<1>2.1.0\g<2>",
            s_content,
        )
        if s_content_new != s_content:
            with open(s_path, "w", encoding="utf-8") as f:
                f.write(s_content_new)
            print(f"Bumped Kotlin Gradle Plugin to 2.1.0 in {s_path}")
        else:
            print(f"Kotlin plugin pattern not updated in {s_path}:\n{s_content}")

def write_png(path, width, height, rgba_bytes):
    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    raw_rows = b"".join(
        b"\x00" + rgba_bytes[y * width * 4 : (y + 1) * width * 4]
        for y in range(height)
    )
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(raw_rows, 9))
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)

def generate_icon(size):
    buf = bytearray(size * size * 4)
    cx = cy = (size - 1) / 2.0
    outer_r = size * 0.46
    for y in range(size):
        for x in range(size):
            dx = (x - cx) / outer_r
            dy = (y - cy) / outer_r
            dist = (dx * dx + dy * dy) ** 0.5
            # Dark charcoal background (#121212)
            r, g, b, a = 18, 18, 18, 255
            if dist <= 1.0:
                # Spotify-style green circle (#1DB954)
                r, g, b = 29, 185, 84
                # Three curved white/dark sound bars inside
                nx = dx
                ny = dy
                bar_hit = False
                for y_off, half_w, curve, thick in [
                    (-0.28, 0.54, 0.14, 0.085),
                    (-0.02, 0.46, 0.12, 0.08),
                    (0.24, 0.36, 0.10, 0.075),
                ]:
                    expected_y = y_off + curve * (nx * nx)
                    if abs(nx) <= half_w and abs(ny - expected_y) <= thick:
                        bar_hit = True
                        break
                if bar_hit:
                    r, g, b = 18, 18, 18
            idx = (y * size + x) * 4
            buf[idx] = r
            buf[idx + 1] = g
            buf[idx + 2] = b
            buf[idx + 3] = a
    return bytes(buf)

def write_all_icons():
    densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, size in densities.items():
        src = os.path.join("android_config", "icons", f"{folder}.png")
        dst = os.path.join("android", "app", "src", "main", "res", folder, "ic_launcher.png")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        if os.path.exists(src):
            shutil.copyfile(src, dst)
            print(f"Copied custom logo icon {src} -> {dst}")
        else:
            write_png(dst, size, size, generate_icon(size))
            print(f"Generated fallback icon {dst} ({size}x{size})")

if __name__ == "__main__":
    patch_gradle()
    write_all_icons()
