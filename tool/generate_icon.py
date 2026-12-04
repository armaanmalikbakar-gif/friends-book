from pathlib import Path
import cairosvg

root = Path(__file__).resolve().parents[1]
source = root / "assets" / "friends_book_icon.svg"
target = root / "assets" / "friends_book_icon.png"
cairosvg.svg2png(url=str(source), write_to=str(target), output_width=1024, output_height=1024)

manifest = root / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
if manifest.exists():
    content = manifest.read_text()
    import re
    content, count = re.subn(r'android:label="[^"]*"', 'android:label="Friends Book"', content, count=1)
    if count == 0:
        content = content.replace('<application', '<application android:label="Friends Book"', 1)
    manifest.write_text(content)
print("Friends Book icon generated; launcher label set.")
