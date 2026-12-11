#!/usr/bin/env python3
"""Maakt het app-icoon (1024x1024, zonder doorzichtigheid): een eenvoudig dartbord.
Gebruik: python3 scripts/maak-icoon.py apple/Darts/Assets.xcassets/AppIcon.appiconset/AppIcon.png"""
import math
import sys
from PIL import Image, ImageDraw

S = 1024
SCHAAL = 4  # eerst groot tekenen, dan verkleinen: gladde randen
N = S * SCHAAL
uit = sys.argv[1]

img = Image.new("RGB", (N, N))
d = ImageDraw.Draw(img)
# achtergrond: donkergroen verloop
for y in range(N):
    t = y / N
    d.line([(0, y), (N, y)], fill=(int(10 + 8 * t), int(70 - 30 * t), int(45 - 15 * t)))

c = N / 2
zwart, room = (24, 24, 24), (238, 226, 196)
rood, groen = (214, 48, 49), (18, 150, 80)


def taart(r, a0, a1, kleur):
    d.pieslice([c - r, c - r, c + r, c + r], a0, a1, fill=kleur)


def cirkel(r, kleur):
    d.ellipse([c - r, c - r, c + r, c + r], fill=kleur)


R = N * 0.40
cirkel(R * 1.08, zwart)  # rand
stap = 360 / 20
for i in range(20):
    a0 = -90 - stap / 2 + i * stap
    a1 = a0 + stap
    vlak = zwart if i % 2 == 0 else room
    ring = rood if i % 2 == 0 else groen
    taart(R, a0, a1, ring)          # dubbel
    taart(R * 0.92, a0, a1, vlak)
    taart(R * 0.62, a0, a1, ring)   # triple
    taart(R * 0.54, a0, a1, vlak)
cirkel(R * 0.11, groen)
cirkel(R * 0.05, rood)

img = img.resize((S, S), Image.LANCZOS)
img.save(uit, "PNG")
print("Icoon gemaakt:", uit)
