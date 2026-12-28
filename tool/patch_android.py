"""Allow network access, set the app name and replace the launcher icon."""

import re
import struct
import zlib
from pathlib import Path

main = Path(__file__).resolve().parent.parent / "android/app/src/main"
manifest = main / "AndroidManifest.xml"
text = manifest.read_text(encoding="utf-8")

if "android.permission.INTERNET" not in text:
    text = text.replace(
        "<application",
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )
if "usesCleartextTraffic" not in text:
    text = text.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)
text = re.sub(r'android:label="[^"]*"', 'android:label="Olive Tasks"', text, count=1)

manifest.write_text(text, encoding="utf-8")
print("AndroidManifest.xml updated")

# Launcher icon: a beige tick on olive green, drawn on a 108 x 108 grid.
OLIVE, BEIGE = (0x55, 0x6B, 0x2F), (0xF5, 0xF0, 0xE6)
TICK = [(35, 55), (48, 68), (74, 41)]
STROKE = 10
NS = 'xmlns:android="http://schemas.android.com/apk/res/android"'


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(content.encode() if isinstance(content, str) else content)


def distance(px, py, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((px - a[0]) * dx + (py - a[1]) * dy) / (dx * dx + dy * dy)))
    return ((px - a[0] - t * dx) ** 2 + (py - a[1] - t * dy) ** 2) ** 0.5


def png(size):
    """Rounded-square icon for Android 7, which has no adaptive icons."""
    scale = 72 / size  # the visible middle of the 108 grid
    radius = size * 0.2
    rows = bytearray()
    for y in range(size):
        rows.append(0)  # PNG filter type for this row
        for x in range(size):
            cx = min(max(x + 0.5, radius), size - radius)
            cy = min(max(y + 0.5, radius), size - radius)
            alpha = max(0, min(1, radius + 0.5 - ((x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2) ** 0.5))
            gx, gy = 18 + (x + 0.5) * scale, 18 + (y + 0.5) * scale
            gap = min(distance(gx, gy, TICK[0], TICK[1]), distance(gx, gy, TICK[1], TICK[2]))
            mix = max(0, min(1, (STROKE / 2 - gap) / scale + 0.5))
            rows.extend(round(o + (b - o) * mix) for o, b in zip(OLIVE, BEIGE))
            rows.append(round(alpha * 255))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(bytes(rows))) + chunk(b"IEND", b"")


res = main / "res"
for folder, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    write(res / f"mipmap-{folder}" / "ic_launcher.png", png(size))

path_data = "M" + " L".join(f"{x},{y}" for x, y in TICK)
write(res / "drawable/ic_tick.xml", f"""<vector {NS}
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:pathData="{path_data}" android:strokeColor="#F5F0E6"
        android:strokeWidth="{STROKE}" android:strokeLineCap="round" android:strokeLineJoin="round"/>
</vector>
""")
write(res / "values/ic_colors.xml", """<resources>
    <color name="ic_olive">#556B2F</color>
</resources>
""")
write(res / "mipmap-anydpi-v26/ic_launcher.xml", f"""<adaptive-icon {NS}>
    <background android:drawable="@color/ic_olive"/>
    <foreground android:drawable="@drawable/ic_tick"/>
</adaptive-icon>
""")
print("Launcher icon replaced")
