from pathlib import Path

src = Path(r'C:/Users/AKAM/Desktop/file_resolve/lib/screens/scanner_screen_restored.dart')
dst = Path(r'C:/Users/AKAM/Desktop/file_resolve/lib/screens/scanner_screen.dart')
if not src.exists():
    raise FileNotFoundError(f'Source missing: {src}')
if not dst.parent.exists():
    raise FileNotFoundError(f'Destination directory missing: {dst.parent}')
text = src.read_text(encoding='utf-8', errors='replace')
dst.write_text(text, encoding='utf-8')
print('wrote', dst)
print('dst size', dst.stat().st_size)
print('dst exists', dst.exists())
print('dst first line', repr(dst.read_text(encoding='utf-8', errors='replace').splitlines()[0]))
