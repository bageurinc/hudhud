import re, sqlite3, sys
src = open(sys.argv[1], encoding='utf8').read()
db = sqlite3.connect(sys.argv[2] if len(sys.argv) > 2 else 'glyph.db')
db.executescript('''
CREATE TABLE glyph (glyph_id INTEGER PRIMARY KEY, font_file TEXT, glyph_code INT, page_number INT, glyph_type_id INT, glyph_type_meta INT, description TEXT);
CREATE TABLE glyph_page_line (glyph_page_line_id INTEGER PRIMARY KEY, glyph_id INT, page_number INT, line_number INT, position INT, line_type TEXT);
CREATE TABLE glyph_ayah (glyph_ayah_id INTEGER PRIMARY KEY, glyph_id INT, sura_number INT, ayah_number INT, position INT);
CREATE TABLE glyph_type (glyph_type_id INTEGER PRIMARY KEY, name TEXT, description TEXT, parent_id INT);
''')
for m in re.finditer(r"^INSERT INTO `(glyph|glyph_page_line|glyph_type|glyph_ayah)` VALUES (.*);$", src, re.M):
    sql = f"INSERT INTO {m.group(1)} VALUES {m.group(2)}".replace("\\'", "''").replace('\\"', '"')
    db.execute(sql)
db.commit()
for t in ('glyph', 'glyph_page_line', 'glyph_type', 'glyph_ayah'):
    print(t, db.execute(f'select count(*) from {t}').fetchone())
print(db.execute("select line_type, count(*) from glyph_page_line group by 1").fetchall())
print(db.execute("select max(line_number) from glyph_page_line").fetchall())
