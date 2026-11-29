"""Makes assets/textures/waves.png: a seamless map of sea waves for the ocean shader.

Red and green hold the slope of the surface (0.5 = level), blue its height. The surface is a sum
of a few hundred sine waves whose wavelengths divide the tile exactly, so it repeats with no seam.
Most of the energy runs with the wind (towards +x), as on a real sea; long waves are tall, short
ones low. Nothing here is taken from anywhere: the file is generated, so it has no licence terms.

Usage: python tools/make_wave_map.py   (needs numpy and Pillow)
"""
import os
import numpy as np
from PIL import Image

SIZE = 1024
rng = np.random.default_rng(20261129)
y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float64) / SIZE * 2.0 * np.pi
height = np.zeros((SIZE, SIZE))
slope_x = np.zeros((SIZE, SIZE))
slope_y = np.zeros((SIZE, SIZE))
for kx in range(-40, 41):
    for ky in range(-40, 41):
        k = np.hypot(kx, ky)
        if k < 2.0 or k > 40.0:
            continue
        along_wind = (kx / k)
        if along_wind <= 0.05:
            continue              # waves travel with the wind, not against it
        # Long waves carry the energy; the spread about the wind direction is fairly narrow.
        amp = k ** -1.9 * along_wind ** 4 * rng.rayleigh(1.0)
        if amp < 1e-4:
            continue
        phase = rng.uniform(0.0, 2.0 * np.pi)
        arg = kx * x + ky * y + phase
        # Sharpened crests (a touch of the next harmonic) make them look like water, not dunes.
        height += amp * (np.sin(arg) + 0.22 * np.sin(2.0 * arg + 1.2))
        d = amp * (np.cos(arg) + 0.44 * np.cos(2.0 * arg + 1.2))
        slope_x += d * kx
        slope_y += d * ky

height = (height - height.min()) / (height.max() - height.min())
scale = 0.5 / max(np.abs(slope_x).max(), np.abs(slope_y).max())
img = np.stack([0.5 + slope_x * scale, 0.5 + slope_y * scale, height], axis=-1)
out = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "waves.png")
Image.fromarray((np.clip(img, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB").save(out, optimize=True)
print("wrote", os.path.normpath(out), "slope scale", scale)
