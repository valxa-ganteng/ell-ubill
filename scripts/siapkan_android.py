from pathlib import Path
import re
import shutil
import struct
import zlib

root = Path(__file__).resolve().parents[1]
android = root / 'android'
if not android.exists():
    raise SystemExit('Jalankan flutter create --platforms=android --project-name ell_ubill . terlebih dahulu.')

manifest = android / 'app/src/main/AndroidManifest.xml'
manifest.parent.mkdir(parents=True, exist_ok=True)
shutil.copyfile(root / 'android_config/AndroidManifest.xml', manifest)
resources = android / 'app/src/main/res'
shutil.copytree(root / 'android_config/res', resources, dirs_exist_ok=True)


def chunk(kind, data):
    return struct.pack('!I', len(data)) + kind + data + struct.pack('!I', zlib.crc32(kind + data) & 0xffffffff)


def icon(size):
    rows = []
    for y in range(size):
        row = bytearray()
        for x in range(size):
            nx = (x + 0.5) / size
            ny = (y + 0.5) / size
            distance = ((nx - 0.5) ** 2 + (ny - 0.5) ** 2) ** 0.5
            color = (9, 9, 13)
            if distance < 0.34:
                color = (255, 45, 120)
                if 0.41 <= nx <= 0.67 and abs(ny - 0.5) <= (0.67 - nx) * 0.62:
                    color = (255, 255, 255)
            row.extend(color)
        rows.append(b'\x00' + bytes(row))
    header = struct.pack('!2I5B', size, size, 8, 2, 0, 0, 0)
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) + chunk(b'IDAT', zlib.compress(b''.join(rows), 9)) + chunk(b'IEND', b'')


for density, size in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    folder = resources / f'mipmap-{density}'
    folder.mkdir(parents=True, exist_ok=True)
    data = icon(size)
    (folder / 'ic_launcher.png').write_bytes(data)
    (folder / 'ic_launcher_round.png').write_bytes(data)

app_gradle = android / 'app/build.gradle.kts'
text = app_gradle.read_text()
text = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23', text)
text = re.sub(r'minSdkVersion\s*\(?\s*flutter\.minSdkVersion\s*\)?', 'minSdk = 23', text)
if 'id("com.google.gms.google-services")' not in text:
    text = text.replace('id("com.android.application")', 'id("com.android.application")\n    id("com.google.gms.google-services")', 1)
if 'checkReleaseBuilds' not in text:
    text += '\nandroid {\n    lint {\n        checkReleaseBuilds = false\n    }\n}\n'
app_gradle.write_text(text)

settings = android / 'settings.gradle.kts'
text = settings.read_text()
if 'com.google.gms.google-services' not in text:
    marker = 'id("com.android.application")'
    if marker not in text:
        raise SystemExit('Plugin Android tidak ditemukan di settings.gradle.kts')
    lines = text.splitlines()
    for index, line in enumerate(lines):
        if marker in line:
            lines.insert(index + 1, '    id("com.google.gms.google-services") version "4.4.4" apply false')
            break
    text = '\n'.join(lines) + '\n'
settings.write_text(text)
