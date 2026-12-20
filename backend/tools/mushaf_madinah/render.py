# Render halaman Mushaf Madinah (KFGQPC, 1405H) dari font halaman resmi KFGQPC
# dan data posisi glyph quran.com-images. Isi font tidak diubah: tiap glyph
# digambar apa adanya, hanya diatur letaknya per baris.
import sqlite3, sys, os
from PIL import Image, ImageDraw, ImageFont

FONT_DIR, OUT, W = sys.argv[1], sys.argv[2], int(sys.argv[3])
pages = range(int(sys.argv[4]), int(sys.argv[5]) + 1)
PHI = (5 ** 0.5 + 1) / 2
H = round(W * PHI)
PX = W / 21 * 96 / 72          # sama dengan generator quran.com (pt W/21 @96dpi)
INK = (0, 0, 0, 255)
db = sqlite3.connect(os.environ.get('GLYPH_DB', 'glyph.db'))
HEADER_BOX = 64544
fonts = {}

def font(name, size):
    key = (name, round(size))
    if key not in fonts:
        fonts[key] = ImageFont.truetype(os.path.join(FONT_DIR, name), round(size), layout_engine=ImageFont.Layout.BASIC)
    return fonts[key]

def lines_of(page):
    rows = db.execute(
        """SELECT gpl.line_number, gpl.line_type, g.font_file, g.glyph_code
             FROM glyph_page_line gpl JOIN glyph g ON g.glyph_id = gpl.glyph_id
            WHERE gpl.page_number = ? ORDER BY gpl.line_number, gpl.position DESC""", (page,)).fetchall()
    out = {}
    for n, t, f, code in rows:
        out.setdefault(n, {'type': t, 'font': f, 'glyphs': []})['glyphs'].append(code)
    return out

def render(page):
    img = Image.new('RGBA', (W, H), (255, 255, 255, 0))
    d = ImageDraw.Draw(img)
    lines = lines_of(page)
    n = max(lines)
    top, bottom = H * 0.025, H * 0.025
    slot = (H - top - bottom) / 15
    if page <= 2:
        # Al-Fatihah dan awal Al-Baqarah: baris lebih sedikit, di tengah halaman.
        slot *= 1.25
        top = (H - slot * n) / 2
    # Beberapa halaman (mis. 270) barisnya lebih lebar: kecilkan font halaman itu
    # agar baris terpanjang muat dalam 91% lebar.
    px = PX
    widest = max((sum(font(l['font'], PX).getlength(chr(c)) for c in l['glyphs'])
                  for l in lines.values() if l['type'] == 'ayah'), default=0)
    if widest > W * 0.92:
        px = PX * W * 0.91 / widest
    for num, line in sorted(lines.items()):
        base = top + slot * (num - 1) + slot * 0.66
        f = font(line['font'], px)
        text = ''.join(chr(c) for c in line['glyphs'])
        if line['type'] == 'sura':
            box = font('QCF_BSML.TTF', PX * 1.65)
            d.text((W / 2, base - slot * 0.12), chr(HEADER_BOX), font=box, fill=INK, anchor='mm')
            d.text((W / 2, base - slot * 0.12), text, font=f, fill=INK, anchor='mm')
        else:
            width = sum(f.getlength(chr(c)) for c in line['glyphs'])
            x = (W - width) / 2
            for c in line['glyphs']:
                d.text((x, base), chr(c), font=f, fill=INK, anchor='ls')
                x += f.getlength(chr(c))
    return img

os.makedirs(OUT, exist_ok=True)
for p in pages:
    render(p).save(os.path.join(OUT, f'{p:03d}.webp'), 'WEBP', quality=85, method=4)
    print(p, flush=True)
