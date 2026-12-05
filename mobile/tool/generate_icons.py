"""Regenerate the code-drawn Zellige star icons (requires Pillow)."""
import json
from math import cos, sin, pi
from pathlib import Path
from PIL import Image, ImageDraw
root = Path(__file__).resolve().parents[1]

def icon(size, transparent=False):
    scale = 4
    n = size * scale
    image = Image.new('RGBA' if transparent else 'RGB', (n, n), (0, 0, 0, 0) if transparent else '#10465a')
    draw = ImageDraw.Draw(image)
    points = []
    for i in range(16):
        angle = -pi / 2 + i * pi / 8
        radius = n * (.32 if i % 2 == 0 else .19)
        points.append((n / 2 + cos(angle) * radius, n / 2 + sin(angle) * radius))
    draw.polygon(points, fill='#d9a441')
    inset = [(n/2 + (x-n/2)*.73, n/2 + (y-n/2)*.73) for x,y in points]
    draw.polygon(inset, fill=(0,0,0,0) if transparent else '#10465a')
    return image.resize((size, size), Image.Resampling.LANCZOS)

icons = root / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for entry in json.loads((icons/'Contents.json').read_text())['images']:
    if 'filename' in entry:
        size = round(float(entry['size'].split('x')[0])*float(entry['scale'].rstrip('x')))
        icon(size).save(icons / entry['filename'])
for density, size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    icon(size).save(root/f'android/app/src/main/res/mipmap-{density}/ic_launcher.png')
for scale in (1,2,3):
    name = 'LaunchImage.png' if scale == 1 else f'LaunchImage@{scale}x.png'
    icon(96*scale, transparent=True).save(root/'ios/Runner/Assets.xcassets/LaunchImage.imageset'/name)
