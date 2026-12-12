#!/usr/bin/env python3
"""Build original, tileable industrial finish maps. Requires NumPy, SciPy and Pillow."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

SIZE = 256
ROOT = Path(__file__).resolve().parents[2]
# Physical tile side in metres, in the same order as the generated material manifest.
TILES = {"enamel": .18, "brushed": .30, "cast": .22, "zinc": .42,
         "concrete": 1.20, "rubber": .20, "polymer": .16, "weave": .08, "ceramic": .24,
         "wired": .10}
Y, X = np.indices((SIZE, SIZE))


def normalized(values):
    return (values - values.mean()) / max(values.std(), 1.e-8)


def make_tile(finish, rng):
    """Return neutral albedo (sRGB), roughness multiplier and height (millimetres)."""
    def grain(sigma):
        return normalized(gaussian_filter(rng.standard_normal((SIZE, SIZE)), sigma, mode="wrap"))

    fine, medium, broad = grain(.55), grain(2.3), grain(12)
    if finish == "enamel":
        # Sprayed orange peel, with a softer lower-frequency paint film.
        peel = .8 * medium + .2 * fine
        return .955 + .009*peel + .009*broad, .89 + .036*peel, .055*peel
    if finish == "brushed":
        # Continuous directional drag lines broken by shorter machine passes.
        lines = .70*grain((.55, 19)) + .30*grain((1.2, 4))
        return .92 + .028*lines, .82 - .075*lines, .038*lines
    if finish == "cast":
        sand = .58*fine + .42*medium
        pits = np.maximum(-medium - 1.0, 0)
        return .92 + .018*sand - .039*pits, .88 + .048*pits, .13*sand - .19*pits
    if finish == "zinc":
        # Toroidal crystals carry facets with a locally coherent growth direction.
        seeds = rng.uniform(0, SIZE, (440, 2))
        pixels = np.stack((Y, X), axis=-1)
        dist, who = cKDTree(seeds, boxsize=SIZE).query(pixels, k=2)
        ids = who[:, :, 0]
        offset = (pixels-seeds[ids]+SIZE/2) % SIZE - SIZE/2
        angle = rng.uniform(0, 2*np.pi, len(seeds))[ids]
        stripe = offset[:, :, 1]*np.cos(angle) + offset[:, :, 0]*np.sin(angle)
        crystal = rng.uniform(-1, 1, len(seeds))[ids]
        facets = .78*crystal + .22*np.cos(stripe*.92)
        boundary = np.exp(-2*(dist[:, :, 1]-dist[:, :, 0]))
        return .91 + .061*facets - .012*boundary, .86 - .095*facets, .09*facets - .035*boundary
    if finish == "concrete":
        stone = .65*grain(1.1) + .35*fine
        void = np.maximum(-stone-1.10, 0)
        trowel = grain((7, 29))
        return .91+.025*trowel+.029*stone-.042*void, .91+.035*void-.023*trowel, .33*stone-.82*void+.16*trowel
    if finish == "rubber":
        mold = .60*grain(.85) + .40*medium
        return .935 + .015*mold, .92 + .030*mold, .057*mold
    if finish == "polymer":
        stipple = np.tanh(.8*medium + .35*fine)
        return .95 + .022*stipple, .87 + .058*stipple, .090*stipple
    if finish == "weave":
        # Alternating warp and weft. Coarser yarns can be read on detached pouches.
        pitch = SIZE / 32
        warp = np.cos(2*np.pi*X/pitch)
        weft = np.cos(2*np.pi*Y/pitch)
        alternate = np.cos(np.pi*(X/pitch))*np.cos(np.pi*(Y/pitch))
        yarn = (warp + weft)*.27 + alternate*(warp-weft)*.46
        return .91+.063*yarn+.009*fine, .90-.054*yarn, .17*yarn+.015*fine
    if finish == "wired":
        # Two embedded 0.8 mm wires cross on a 12.5 mm pitch. The rolled glass
        # has a slight optical ripple; the wire is under the surface.
        pitch = SIZE / 8
        dist_x = abs((X + .35*np.sin(2*np.pi*Y/SIZE)) % pitch-pitch/2)
        dist_y = abs((Y + .35*np.sin(4*np.pi*X/SIZE)) % pitch-pitch/2)
        wire = np.exp(-.75*np.minimum(dist_x, dist_y)**4)
        return .98-.48*wire+.006*broad, .95+.012*medium, .03*medium
    if finish == "ceramic":
        glaze = .6*broad + .4*medium
        return .97+.008*glaze, .9+.03*glaze, .025*glaze
    raise ValueError(finish)


def save_image(values, path):
    Image.fromarray(np.rint(np.clip(values, 0, 1)*255).astype(np.uint8)).save(path, optimize=True)


def build(destination):
    destination.mkdir(parents=True, exist_ok=True)
    for index, (finish, metres) in enumerate(TILES.items()):
        albedo, roughness, height = make_tile(finish, np.random.default_rng(26000 + index))
        # Central differences with periodic neighbors. +Y normal faces increasing texture V
        # inversely in Godot's OpenGL-style normal convention.
        spacing_mm = metres * 1000 / SIZE
        dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2*spacing_mm)
        dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2*spacing_mm)
        normal = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
        normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
        for suffix, values in (("albedo", albedo), ("roughness", roughness), ("normal", normal*.5+.5)):
            save_image(values, destination / f"{finish}_{suffix}.png")


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--output", type=Path, default=ROOT/"data/materials/finishes")
    build(args.parse_args().output)
