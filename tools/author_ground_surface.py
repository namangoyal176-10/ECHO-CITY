"""Generate a small, repeatable mineral and soil atlas for Ashwood."""
from pathlib import Path

import numpy as np
from PIL import Image

out = Path(__file__).resolve().parents[1] / "assets/art6"
size = 512
rng = np.random.default_rng(713)

def octave(cells):
    knots = rng.integers(0, 256, (cells, cells), dtype=np.uint8)
    padded = np.pad(knots, 2, mode="wrap")
    pixels = size // cells
    expanded = Image.fromarray(padded).resize(((cells + 4) * pixels,) * 2, Image.Resampling.BICUBIC)
    start = pixels * 2
    return np.asarray(expanded, dtype=float)[start:start + size, start:start + size] / 255.

patches, grain, chips = octave(8), octave(64), octave(128)
flecks = rng.random((size, size))
height = (patches*.36 + grain*.22 + chips*.15 + flecks*.13)
soil = np.array([74., 80., 67.]) + (patches-.5)[..., None] * [26., 37., 21.]
soil += (grain + chips + flecks - 1.5)[..., None] * [17., 18., 16.]
soil[height>.63] += [12., 11., 7.]
Image.fromarray(soil.clip(0,255).astype("uint8")).save(out / "ashwood_soil.jpg", quality=91, optimize=True)
x = (np.roll(height,1,1) - np.roll(height,-1,1)) * 2.5
y = (np.roll(height,-1,0) - np.roll(height,1,0)) * 2.5
normal = np.stack((x,y,np.ones_like(x)),axis=-1)
normal /= np.linalg.norm(normal,axis=-1,keepdims=True)
Image.fromarray(((normal*.5+.5)*255).astype("uint8")).save(out / "ashwood_normal.jpg", quality=91, optimize=True)
