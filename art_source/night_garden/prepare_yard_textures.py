"""Prepare the local night-yard texture set. Requires numpy and opencv-python."""

import shutil
import sys
from pathlib import Path

import cv2 as cv
import numpy as np


def prepare_pine(library):
    maps = library / "pine_tree_01" / "textures"
    rgb = cv.imread(str(maps / "pine_tree_01_twig_diff_1k.jpg"))
    mask = cv.imread(str(maps / "pine_tree_01_twig_alpha_1k.png"), cv.IMREAD_GRAYSCALE)
    outline = np.float32([(0,14),(65,8),(89,21),(100,70),(86,124),(79,166),
                          (64,199),(42,204),(20,172),(2,121)])
    stencil = np.zeros_like(mask)
    cv.fillPoly(stencil, [np.int32(outline * mask.shape[0] / 450)], 255)
    rgb = cv.resize(rgb, (mask.shape[1], mask.shape[0]))
    rgb = np.uint8(np.clip(rgb * np.float32([.91, 1.08, .90]), 0, 255))
    card = np.dstack((rgb, np.minimum(stencil, mask)))[:470, :225]
    cv.imwrite(str(maps / "paired_twig.png"), card)


def prepare_timber(library):
    maps = library / "wooden_rough_planks"
    rgb = cv.imread(str(maps / "wooden_rough_planks_diff_1k.jpg"))
    luma = cv.cvtColor(rgb, cv.COLOR_BGR2GRAY)[:, :, None]
    warm = (luma * .71 + rgb * .29) * np.float32([.74, .90, 1.09])
    output = np.uint8(np.clip(warm, 0, 255))
    cv.imwrite(str(maps / "cabin_warm_diff.jpg"), output, [cv.IMWRITE_JPEG_QUALITY, 94])


def prepare_ground(library, export):
    grass = library / "Grass005"
    ao = cv.imread(str(grass / "Grass005_1K-JPG_AmbientOcclusion.jpg"), cv.IMREAD_GRAYSCALE)
    rough = cv.imread(str(grass / "Grass005_1K-JPG_Roughness.jpg"), cv.IMREAD_GRAYSCALE)
    packed = cv.merge([np.zeros_like(ao), rough, ao])
    cv.imwrite(str(export / "lawn_arm.jpg"), packed, [cv.IMWRITE_JPEG_QUALITY, 96])
    shutil.copyfile(grass / "Grass005_1K-JPG_Color.jpg", export / "lawn_color.jpg")
    shutil.copyfile(grass / "Grass005_1K-JPG_NormalGL.jpg", export / "lawn_normal.jpg")
    for channel in ("diff", "nor_gl", "arm"):
        filename = f"forest_ground_04_{channel}_1k.jpg"
        shutil.copyfile(library / "forest_ground_04" / filename, export / filename)


def prepare_foliage(library):
    maps = {
        "wild_rooibos_bush": "wild_rooibos_bush_diff_1k.jpg",
        "pine_sapling_small": "pine_sapling_small_twig_diff_1k.jpg",
        "tree_small_02": "tree_small_02_leaves_diff_1k.jpg",
        "fir_sapling": "fir_sapling_twigs_diff_1k.jpg",
        "grass_bermuda_01": "grass_bermuda_01_diff_1k.jpg",
        "fern_02": "fern_02_diff_1k.jpg",
    }
    for asset, filename in maps.items():
        directory = library / asset / "textures"
        rgb = cv.imread(str(directory / filename))
        alpha = cv.imread(str(directory / "coverage.png"), cv.IMREAD_GRAYSCALE)
        alpha = cv.resize(alpha, (rgb.shape[1], rgb.shape[0]), interpolation=cv.INTER_AREA)
        cv.imwrite(str(directory / "cutout.png"), np.dstack((rgb, alpha)))


if __name__ == "__main__":
    library, export = map(Path, sys.argv[1:])
    export.mkdir(parents=True, exist_ok=True)
    prepare_pine(library)
    prepare_timber(library)
    prepare_ground(library, export)
    prepare_foliage(library)
