"""Generates the app icon (assets/icon.png) and writes iOS + Windows icon files.
Run: python tool/make_icon.py"""
import os, re
from PIL import Image, ImageDraw

S = 1024
img = Image.new('RGB', (S, S), '#121212')
d = ImageDraw.Draw(img)
# warm gradient circle
for r in range(420, 0, -4):
    t = r / 420
    col = (int(255 * (0.75 + 0.25 * t)), int(107 * t + 60 * (1 - t)), int(74 * t + 40 * (1 - t)))
    d.ellipse([S/2 - r, S/2 - r, S/2 + r, S/2 + r], fill=col)
# music note
w = '#121212'
d.rounded_rectangle([560, 250, 610, 690], radius=20, fill=w)          # stem
d.polygon([(560, 250), (760, 300), (760, 400), (610, 360)], fill=w)  # flag
d.ellipse([380, 600, 610, 790], fill=w)                               # head
img.save('assets/icon.png')

ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for f in os.listdir(ios):
    m = re.match(r'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png', f)
    if m:
        px = round(float(m.group(1)) * int(m.group(2)))
        img.resize((px, px), Image.LANCZOS).save(os.path.join(ios, f))
img.save('windows/runner/resources/app_icon.ico', sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
print('icons written')
