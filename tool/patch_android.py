"""Allow network access (including plain http for a laptop server) and set the app name."""

import re
from pathlib import Path

manifest = Path(__file__).resolve().parent.parent / "android/app/src/main/AndroidManifest.xml"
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
