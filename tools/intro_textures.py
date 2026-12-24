# Bilder für das Intro-Büro (24.12.2026): Bildschirm mit Prüfprotokoll, Kinderzeichnung, Prüfblatt. Alles selbst gezeichnet.
# Aufruf: python3 tools/intro_textures.py  → assets/textures/house/intro_*.png/jpg
import random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
F = "assets/fonts/"
OUT = "assets/textures/house/"
reg = lambda s: ImageFont.truetype(F + "BarlowCondensed-Regular.ttf", s)
med = lambda s: ImageFont.truetype(F + "BarlowCondensed-Medium.ttf", s)

# --- Bildschirm ---
W, H = 1280, 768
im = Image.new("RGB", (W, H), (28, 34, 44)); d = ImageDraw.Draw(im)
d.rectangle((0, 0, W, 54), fill=(44, 58, 78)); d.text((22, 11), "REZORT INDUSTRIES", font=med(30), fill=(214, 224, 238))
d.text((290, 14), "Prüfverwaltung  ·  Abnahme Baureihe W", font=reg(27), fill=(160, 178, 202))
d.rectangle((0, 54, 220, H - 46), fill=(34, 42, 55))
for i, t in enumerate(["Aufträge", "Prüflinge", "Abnahmen", "Messreihen", "Archiv"]):
    y = 82 + i * 50
    if i == 2: d.rectangle((0, y - 8, 220, y + 36), fill=(58, 80, 110))
    d.text((26, y), t, font=reg(27), fill=(200, 212, 228))
x0 = 248; cols = [0, 130, 360, 560, 770]
d.text((x0, 72), "Abnahmeprotokoll – Termin morgen, 08:00", font=med(32), fill=(232, 238, 246))
for c, t in zip(cols, ["Prüfling", "Kopplung", "Drift", "Dichtheit", "Ergebnis"]):
    d.text((x0 + c, 126), t, font=med(25), fill=(140, 160, 186))
d.line((x0, 160, W - 28, 160), fill=(80, 98, 122), width=2)
random.seed(17)
for i in range(11):
    y = 168 + i * 42; nr = 11 + i
    if i % 2: d.rectangle((x0 - 8, y - 3, W - 24, y + 37), fill=(33, 40, 52))
    done = nr < 19; bad = nr == 17
    col = (222, 122, 104) if bad else ((196, 208, 224) if done else (112, 126, 146))
    vals = ["W-%d" % nr, "instabil" if bad else ("%.3f" % random.uniform(.971, .998)).replace(".", ","), ("%.2f %%" % (4.87 if bad else random.uniform(.05, .4))).replace(".", ","), "i. O.", "Ausschuss" if bad else "bestanden"]
    if not done: vals = ["W-%d" % nr, "–", "–", "–", "offen"]
    for c, t in zip(cols, vals): d.text((x0 + c, y), t, font=reg(28), fill=col)
d.rectangle((x0, 648, x0 + 230, 694), fill=(62, 104, 150)); d.text((x0 + 34, 655), "Abnahme erteilen", font=med(26), fill=(236, 242, 250))
d.text((x0 + 260, 656), "3 von 11 Prüflingen offen", font=reg(26), fill=(200, 176, 120))
d.rectangle((0, H - 46, W, H), fill=(18, 22, 30))
for i in range(5): d.rounded_rectangle((18 + i * 46, H - 37, 46 + i * 46, H - 9), 5, fill=[(70, 110, 160), (190, 160, 80), (90, 140, 100), (90, 96, 110), (150, 80, 80)][i])
im.save(OUT + "intro_screen.png")

# --- Kinderzeichnung (Haus, Baum, Sonne, vier Leute) ---
random.seed(6)
S = 2
W, H = 640 * S, 460 * S
im = Image.new("RGB", (W, H), (240, 236, 224)); d = ImageDraw.Draw(im)
def crayon(pts, col, w=5):
    for k in range(5):
        q = [(x * S + random.gauss(0, 1.6 * S), y * S + random.gauss(0, 1.6 * S)) for x, y in pts]
        c = tuple(min(255, max(0, v + random.randint(-16, 16))) for v in col)
        d.line(q, fill=c, width=max(1, int(w * S * random.uniform(.3, .55))), joint="curve")
def curve(f, a, b, n=26): return [f(a + (b - a) * i / n) for i in range(n + 1)]
def circ(x, y, r, col, w=5): crayon(curve(lambda t: (x + r * math.cos(t), y + r * math.sin(t)), 0, 6.6), col, w)
def scrib(x0, y0, x1, y1, col, step=7, w=5):
    y = y0
    while y < y1:
        crayon([(x0 + random.uniform(-5, 6), y), (x1 + random.uniform(-6, 5), y + random.uniform(-4, 5))], col, w); y += step
scrib(8, 418, 632, 446, (70, 150, 60)); scrib(8, 10, 632, 34, (90, 150, 215), 8)
scrib(70, 250, 236, 415, (150, 92, 50), 11, 6); crayon([(68, 418), (68, 250), (238, 250), (238, 418)], (96, 55, 30), 7)
crayon([(52, 254), (152, 160), (254, 254), (52, 254)], (190, 50, 40), 8); scrib(118, 205, 190, 246, (200, 62, 48), 9)
crayon([(130, 416), (130, 335), (175, 335), (175, 416)], (60, 40, 30), 6); crayon([(86, 275), (118, 275), (118, 305), (86, 305), (86, 275)], (240, 200, 60), 7)
crayon([(205, 192), (205, 160), (222, 160), (222, 208)], (90, 50, 40), 6); crayon(curve(lambda t: (214 + 9 * math.sin(t * 2), 155 - 12 * t), 0, 5), (140, 140, 145), 4)
circ(560, 78, 32, (245, 195, 40), 8); scrib(538, 60, 582, 98, (250, 205, 50), 8, 6)
for k in range(10):
    a = k * math.tau / 10; crayon([(560 + 42 * math.cos(a), 78 + 42 * math.sin(a)), (560 + 64 * math.cos(a), 78 + 64 * math.sin(a))], (245, 185, 40), 5)
crayon([(585, 418), (585, 330)], (110, 70, 40), 10)
for k in range(3): crayon([(545, 340 - k * 42), (585, 278 - k * 42), (625, 340 - k * 42), (545, 340 - k * 42)], (40, 120, 55), 7)
def person(x, h, col, hair, skirt=False):
    y = 418; hd = h * .13
    circ(x, y - h + hd, hd, (225, 160, 120), 5); crayon(curve(lambda t: (x + hd * 1.15 * math.cos(t), y - h + hd + hd * 1.15 * math.sin(t)), math.pi, math.tau), hair, 6)
    for s in (-1, 1): crayon([(x + s * hd * .4, y - h + hd * .9), (x + s * hd * .4 + 1, y - h + hd * .9 + 2)], (30, 30, 40), 5)
    crayon(curve(lambda t: (x + hd * .5 * math.cos(t), y - h + hd * 1.2 + hd * .4 * math.sin(t)), .3, 2.8), (200, 50, 50), 3)
    t0 = y - h + hd * 2; b = y - h * .36
    if skirt: crayon([(x, t0), (x - h * .17, b + 8), (x + h * .17, b + 8), (x, t0)], col, 7); scrib(x - h * .09, t0 + 18, x + h * .09, b + 6, col, 8)
    else: scrib(x - h * .1, t0 + 4, x + h * .1, b, col, 7)
    for s in (-1, 1): crayon([(x + s * 5, b), (x + s * h * .09, y)], (50, 60, 110), 6); crayon([(x + s * h * .08, t0 + 12), (x + s * h * .24, t0 + h * .2)], col, 5)
person(300, 170, (60, 90, 190), (70, 45, 30)); person(376, 158, (200, 60, 120), (150, 90, 40), True)
person(444, 118, (235, 150, 40), (150, 95, 45), True); person(502, 92, (70, 160, 80), (80, 50, 30))
fo = ImageFont.truetype(F + "Caveat.ttf", 62 * S)
for k, (ch, c) in enumerate(zip("PAPA", [(200, 40, 40), (40, 90, 200), (50, 150, 60), (230, 140, 30)])):
    t = Image.new("RGBA", (90 * S, 100 * S)); ImageDraw.Draw(t).text((14 * S, 4 * S), ch, font=fo, fill=c + (255,), stroke_width=2 * S, stroke_fill=c + (255,))
    t = t.rotate(random.uniform(-14, 14), resample=Image.BICUBIC); im.paste(t, ((268 + k * 44) * S, (126 + random.randint(-7, 7)) * S), t)
im.resize((640, 460), Image.LANCZOS).save(OUT + "intro_drawing.jpg", quality=90)

# --- Prüfblatt auf dem Papierstapel ---
W, H = 420, 594
im = Image.new("RGB", (W, H), (226, 223, 212)); d = ImageDraw.Draw(im)
d.text((32, 28), "REZORT INDUSTRIES", font=med(26), fill=(40, 48, 62)); d.text((32, 60), "Laufzettel Prüfling", font=reg(24), fill=(70, 74, 82))
d.line((32, 98, W - 32, 98), fill=(60, 64, 72), width=2)
random.seed(3)
for i in range(13):
    y = 116 + i * 29; d.line((32, y + 24, W - 32, y + 24), fill=(170, 168, 160)); d.rectangle((32, y + 6, 32 + random.randint(70, 130), y + 14), fill=(120, 122, 126))
    d.rectangle((210, y + 6, 210 + random.randint(30, 150), y + 14), fill=(150, 152, 156))
ho = ImageFont.truetype(F + "Caveat.ttf", 40); d.text((60, 512), "bis morgen!", font=ho, fill=(40, 60, 150))
im.save(OUT + "intro_sheet.png")
