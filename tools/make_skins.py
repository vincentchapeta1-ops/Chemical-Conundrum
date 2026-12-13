## Builds the two apprentice skins from Kenney's Protagonists textures (CC0).
## Head and hair from a skater skin, clothes from the adventurer skin, tunic recolored.
import sys, colorsys
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
adv = Image.open(src + '/adventurer.png').convert('RGBA')

def recolor(img, box, hue, sat_mul=1.0, val_mul=1.0):
    px = img.load()
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.14 < h < 0.42 and s > 0.12:      # the green tunic
                r2, g2, b2 = colorsys.hsv_to_rgb(hue, min(1, s * sat_mul), min(1, v * val_mul))
                px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)

def make(head_skin, hue, name, sat=1.6, val=0.9, pants=None):
    img = adv.copy()
    head = Image.open(src + '/' + head_skin + '.png').convert('RGBA')
    img.paste(head.crop((0, 0, 636, 478)), (0, 0))
    recolor(img, (0, 493, 612, 1024), hue, sat, val)
    if pants:
        recolor_pants(img, pants)
    img.save(out + '/' + name + '.png')

def recolor_pants(img, rgb_mul):
    px = img.load()
    for y in range(763, 1024):
        for x in range(612, 1024):
            r, g, b, a = px[x, y]
            px[x, y] = (int(r * rgb_mul[0]), int(g * rgb_mul[1]), int(b * rgb_mul[2]), a)

make('skater-feminine', 0.77, 'apprentice-ada')                          # purple tunic
make('skater-masculine', 0.58, 'apprentice-rafa', 1.5, 0.95, (0.55, 0.45, 0.42))  # blue tunic, brown trousers
