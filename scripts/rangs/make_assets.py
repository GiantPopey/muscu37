"""Images des rangs pour l'app, à partir des dessins sources (fond blanc).

python3 make_assets.py <dossier des sources>
Sources : rangN.png (relâché) et, si elles existent, rangN_mid1.png, rangN_mid2.png, rangN_pose.png.
Toutes les images d'un rang partagent le même cadre : elles restent alignées pendant l'animation.
Sorties dans Muscu37/Assets.xcassets : rangN[_mid1|_mid2|_pose] (hauteur 640, pieds au ras du bas)
et rangN_near/_hint/_shadow (flous, demi-résolution, marge de 12,5 % de chaque côté).
"""
import json, os, sys
import numpy as np, cv2
from PIL import Image, ImageFilter, ImageOps

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'Muscu37', 'Assets.xcassets')
H = 640
FRAMES = ['', '_mid1', '_mid2', '_pose']

def cutout(path):
    src = Image.open(path).convert('RGB')
    # Hauteur commune de 1536 px sans jamais déformer (certaines sources sont carrées)
    im = np.array(src.resize((round(src.width * 1536 / src.height), 1536), Image.LANCZOS))
    bg = (im.min(2) > 236).astype(np.uint8)
    n, lab = cv2.connectedComponents(bg)
    edge = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])) - {0}
    a = (~np.isin(lab, list(edge))).astype(np.uint8) * 255
    a = cv2.GaussianBlur(a, (3, 3), 0)
    return Image.fromarray(np.dstack([im, a]))

def save(img, name):
    d = os.path.join(OUT, name + '.imageset'); os.makedirs(d, exist_ok=True)
    img.save(os.path.join(d, name + '.png'))
    json.dump({'images': [{'idiom': 'universal', 'filename': name + '.png'}], 'info': {'author': 'xcode', 'version': 1}},
              open(os.path.join(d, 'Contents.json'), 'w'), indent=1)

def blurred(base, mode):
    h = H // 2
    b = base.resize((round(base.width * h / base.height), h), Image.LANCZOS)
    m = round(h * 0.125)
    rgb, a = b.convert('RGB'), b.getchannel('A')
    if mode == 'near':
        g = ImageOps.grayscale(rgb).convert('RGB'); rgb = Image.blend(rgb, g, 0.5); r, op, sc = 5, 1.0, 1.0
    elif mode == 'hint':
        rgb = Image.new('RGB', b.size, 'black'); r, op, sc = 7, 0.6, 1.0
    else:
        rgb = Image.new('RGB', b.size, 'black'); r, op, sc = 18, 0.45, 0.8
    fig = Image.merge('RGBA', (*rgb.split(), a.point(lambda v: int(v * op))))
    if sc != 1:
        fig = fig.resize((round(fig.width * sc), round(fig.height * sc)), Image.LANCZOS)
    c = Image.new('RGBA', (b.width + 2 * m, h + 2 * m), (0, 0, 0, 0))
    c.alpha_composite(fig, ((c.width - fig.width) // 2, m + h - fig.height))
    return c.filter(ImageFilter.GaussianBlur(r))

for k in range(1, 11):
    names = [f'rang{k}{s}' for s in FRAMES if os.path.exists(os.path.join(SRC, f'rang{k}{s}.png'))]
    cuts = {n: cutout(os.path.join(SRC, n + '.png')) for n in names}
    boxes = [c.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox() for c in cuts.values()]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    p = round((y1 - y0) * 0.01)
    wmax = min(c.width for c in cuts.values())
    box = (max(0, x0 - p), max(0, y0 - p), min(wmax, x1 + p), y1)
    for n, c in cuts.items():
        c = c.crop(box); c = c.resize((round(c.width * H / c.height), H), Image.LANCZOS)
        save(c, n)
        if n == f'rang{k}':
            for mode in ('near', 'hint', 'shadow'):
                save(blurred(c, mode), f'{n}_{mode}')
    print(k, names, box)
