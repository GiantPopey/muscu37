"""Calques des muscles sans débordement.
Chaque zone claire est remplie depuis son centre (watershed) ; le gris et les traits
(<= 206) appartiennent à une zone « interdite », donc aucune couleur ne franchit un trait.
"""
import cv2, numpy as np, os, json, sys
from PIL import Image
from skimage.segmentation import watershed
from groups import G, EX
A = "/home/claude/muscu37/Muscu37/Assets.xcassets"
P = (215, 25, 63); S = (245, 154, 174)
DARK = 206

def imageset(name, img):
    d = f"{A}/{name}.imageset"; os.makedirs(d, exist_ok=True)
    img.save(f"{d}/{name}.png")
    json.dump({"images": [{"filename": f"{name}.png", "idiom": "universal"}],
               "info": {"author": "xcode", "version": 1}}, open(f"{d}/Contents.json", "w"))

def basins(src):
    base = cv2.imread(f"{src}_clean.png"); g = cv2.cvtColor(base, cv2.COLOR_BGR2GRAY)
    lab = np.load(f"{src}_lab.npy").astype(np.int32)
    white = (g >= 246).astype(np.uint8)
    n, cc = cv2.connectedComponents(white, connectivity=4)
    border = np.unique(np.concatenate([cc[0], cc[-1], cc[:, 0], cc[:, -1]]))
    bg = np.isin(cc, border) & (white > 0)
    markers = lab.copy()
    BLOCK = lab.max() + 1
    markers[(g <= DARK) | bg] = BLOCK            # traits, gris et fond : zone interdite
    ws = watershed(255 - g.astype(np.int32), markers, connectivity=1)
    ws[ws == BLOCK] = 0
    alpha = np.clip((g.astype(float) - DARK) / (228 - DARK), 0, 1)
    alpha[bg] = 0
    return g, ws, alpha

if __name__ == "__main__":
    for sex, src in [("h", "homme"), ("f", "femme")]:
        g, ws, alpha = basins(src)
        np.save(f"{src}_ws.npy", ws)
        for ex, (p, s) in EX.items():
            rgba = np.zeros((*g.shape, 4), np.uint8)
            for keys, col in ((s, S), (p, P)):
                for k in keys.split():
                    m = np.isin(ws, G[src][k]) & (alpha > 0)
                    rgba[m, :3] = col
                    rgba[m, 3] = (alpha[m] * 255).astype(np.uint8)
            imageset(f"anat_{sex}_{ex}", Image.fromarray(rgba, "RGBA"))
        print(sex, "ok")
