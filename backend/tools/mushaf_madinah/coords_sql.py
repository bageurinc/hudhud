# Koordinat ayat Mushaf Madinah (hasil render.py, per mil 0..1000) -> SQL untuk D1 (mushaf_ayah_coordinates, status published).
# Pakai: python3 coords_sql.py <coords_dir> <pages.json dari /mushaf/madinah/pages> <out_dir>
# Satu halaman gambar (hal) bisa punya beberapa `sequence` (juz 30: satu entri per surah); koordinat yang sama dipasang di semuanya.
import json, os, sys

coords_dir, pages_json, out_dir = sys.argv[1:4]
pages = json.load(open(pages_json))['data']
by_hal = {}
for p in pages:
    by_hal.setdefault(p['hal'], []).append(p)
os.makedirs(out_dir, exist_ok=True)

def q(s):
    return "'" + str(s).replace("'", "''") + "'"

rows = []
for hal in sorted(by_hal):
    f = os.path.join(coords_dir, f'{hal:03d}.json')
    for a in json.load(open(f)):
        for p in by_hal[hal]:
            rows.append(
                f"INSERT OR REPLACE INTO mushaf_ayah_coordinates (mode, page_sequence, surah_number, ayah_number, surah_name, arabic_text, bounding_box, marker_box, highlight_boxes, status) VALUES "
                f"('madinah', {p['id']}, {a['surah']}, {a['ayah']}, {q(p['surat'])}, '', {q(json.dumps(a['bounding_box']))}, {q(json.dumps(a['marker_box']))}, {q(json.dumps(a['highlight_boxes']))}, 'published');")
files = [["DELETE FROM mushaf_ayah_coordinates WHERE mode = 'madinah';"]] + [rows[i:i + 400] for i in range(0, len(rows), 400)]
for i, chunk in enumerate(files):
    open(os.path.join(out_dir, f'{i:03d}.sql'), 'w').write('\n'.join(chunk) + '\n')
print(len(rows), 'koordinat,', len(files), 'berkas')
