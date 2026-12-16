#!/usr/bin/env python3
"""Download the original level-one image and audio assets from the existing repository."""
from pathlib import Path
from urllib.request import urlretrieve

ROOT = Path(__file__).resolve().parents[1]
BASE = "https://raw.githubusercontent.com/romanftoo/primadonna-mobile/main/"
FILES = [
    "images/hero.png",
    "images/enemy1.png",
    "images/enemy2.png",
    "images/enemy3.png",
    "images/vodka.png",
    "images/brick_wall.jpg",
    "audio/bgMusic.mp3",
    "audio/huntMusic.mp3",
    "audio/dot.mp3",
    "audio/eat.mp3",
    "audio/bonk1.mp3",
    "audio/bonk2.mp3",
    "audio/bonk3.mp3",
    "audio/bonk4.mp3",
    "audio/bonk5.mp3",
    "audio/vodka.mp3",
    "audio/booster_vodka.mp3",
    "audio/death.mp3",
    "audio/win.mp3",
]
for relative in FILES:
    target = ROOT / "assets" / Path(relative).name
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists() and target.stat().st_size:
        print(f"Skip existing: {target.name}")
        continue
    print(f"Downloading {relative}")
    urlretrieve(BASE + relative, target)
print("Asset download complete.")
