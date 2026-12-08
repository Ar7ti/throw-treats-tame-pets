"""Cut pet icons out of PetIconStage.luau screenshots.

Usage: python3 tools/build/pet_icons.py <ids comma list> <page0.jpg> [<page1.jpg> ...]
The ids are what PetIconStage.luau returned (grid order). Each 12-stud cell is cropped, the magenta backdrop is keyed
out (soft edge + despill), the pet is trimmed, padded to 90% and saved as assets/pets/icons/<PetId>.png (256 px).
Camera of the captures: FOV 15, 255 studs in front of the page centre.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

COLS, ROWS, CELL_STUDS, DISTANCE, FOV = 8, 5, 12, 255, 15
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "pets", "icons")


def main():
    ids = sys.argv[1].split(",")
    pages = [np.asarray(Image.open(p).convert("RGB")).astype(np.float32) for p in sys.argv[2:]]
    height, width = pages[0].shape[:2]
    cell = CELL_STUDS * height / (2 * DISTANCE * math.tan(math.radians(FOV / 2)))
    os.makedirs(OUT, exist_ok=True)
    for index, pet_id in enumerate(ids):
        page, k = divmod(index, COLS * ROWS)
        col, row = k % COLS, k // COLS
        cx = width / 2 + (col - (COLS - 1) / 2) * cell
        cy = height / 2 + (row - (ROWS - 1) / 2) * cell
        x0, y0 = int(cx - cell / 2), int(cy - cell / 2)
        crop = pages[page][max(0, y0) : y0 + int(cell), max(0, x0) : x0 + int(cell)]
        r, g, b = crop[..., 0], crop[..., 1], crop[..., 2]
        magenta = np.minimum(r, b) - g
        alpha = np.clip((150 - magenta) / 90, 0, 1)
        spill = np.clip(magenta - 40, 0, None) * (1 - alpha)
        rgb = crop.copy()
        rgb[..., 0] -= spill * 0.6
        rgb[..., 2] -= spill * 0.6
        image = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8), "RGBA")
        image = image.crop(image.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
        side = int(max(image.size) / 0.9)
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.paste(image, ((side - image.size[0]) // 2, (side - image.size[1]) // 2))
        canvas.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, f"{pet_id}.png"))
    print(f"{len(ids)} icons -> {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
