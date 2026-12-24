#!/usr/bin/env bash
# Smoke test Worker yang sudah ter-deploy.
# Pemakaian: bash tools/smoke_test.sh https://hud2.<subdomain>.workers.dev
# Tambahkan endpoint baru ke daftar CHECKS saat endpoint itu dibuat.
set -uo pipefail

BASE="${1:?URL Worker wajib diisi}"
BASE="${BASE%/}"
fail=0

check() {
  local path="$1" expect="$2"
  local body code
  for attempt in 1 2 3 4 5; do
    body=$(curl -sS -m 20 -w '\n%{http_code}' "$BASE$path" 2>&1) || true
    code="${body##*$'\n'}"
    body="${body%$'\n'*}"
    [ "$code" = "200" ] && break
    sleep $((attempt * 3))
  done
  if [ "$code" != "200" ]; then
    echo "FAIL $path -> HTTP $code"; echo "$body" | head -c 500; echo
    fail=1; return
  fi
  if [ -n "$expect" ] && ! grep -q -- "$expect" <<<"$body"; then
    echo "FAIL $path -> 200 tapi tidak memuat '$expect'"; echo "$body" | head -c 500; echo
    fail=1; return
  fi
  echo "OK   $path"
}

# POST JSON; lolos jika kode HTTP termasuk salah satu dari $3 (dipisah koma)
# dan respons memuat $4. Tidak di-retry agar tidak membuat data ganda.
post() {
  local path="$1" data="$2" codes="$3" expect="$4"
  local body code
  body=$(curl -sS -m 20 -w '\n%{http_code}' -H 'Content-Type: application/json' \
    -X POST --data "$data" "$BASE$path" 2>&1) || true
  code="${body##*$'\n'}"
  body="${body%$'\n'*}"
  if [[ ",$codes," != *",$code,"* ]]; then
    echo "FAIL POST $path -> HTTP $code (harap $codes)"; echo "$body" | head -c 500; echo
    fail=1; return
  fi
  if [ -n "$expect" ] && ! grep -q -- "$expect" <<<"$body"; then
    echo "FAIL POST $path -> $code tapi tidak memuat '$expect'"; echo "$body" | head -c 500; echo
    fail=1; return
  fi
  echo "OK   POST $path ($code)"
}

# path                         teks yang wajib ada di respons
check "/"                       '"status":"online"'
check "/api/v1/quran/surah"     ''
check "/api/v1/doa/category"    ''
check "/api/v1/waktusolat"      ''
check "/api/v1/quran/tafsir/1/1"  '"source":"kemenag"'
check "/api/v1/quran/surah?search=al%20baqarah" '"nama":"Al-Baqarah"'
check "/api/v1/quran/surah/114"   '"inQuran":6236'
check "/api/v1/quran/search?q=2:255" '"ayat":255'
check "/api/v1/quran/tajwid/hukum" '"kode":"ghunnah"'
check "/api/v1/quran/tajwid/surah/1" '"anotasi"'
check "/fe/cms/" "Hudhud CMS"
check "/api/v1/quran/juz/30"      '"end":{"surah":114'
check "/api/v1/waktusolat?latitude=-6.2088&longitude=106.8456&tz=Asia/Jakarta" '"timezone":"Asia/Jakarta"'

# Tanpa login: ubah profil, buat akun lewat /profile, dan CMS harus ditolak.
status() {
  local method="$1" path="$2" expect="$3"
  local code
  code=$(curl -sS -m 20 -o /dev/null -w '%{http_code}' -X "$method" -H 'Content-Type: application/json' \
    --data '{}' "$BASE$path" 2>&1) || true
  if [[ ",$expect," == *",$code,"* ]]; then echo "OK   $method $path ($code)"; else
    echo "FAIL $method $path -> HTTP $code (harap $expect)"; fail=1; fi
}
status PUT  /api/v1/profile/1 401
status POST /api/v1/profile   "401,503"
status POST /api/v1/cms/doa   "401,503"
status POST /api/v1/cms/artikel "401,503"

# Auth email: akun uji tetap (dibuat sekali, 409 di run berikutnya), lalu login.
SMOKE_EMAIL="${SMOKE_EMAIL:-smoke-test@hudhud.invalid}"
SMOKE_PASSWORD="${SMOKE_PASSWORD:-smoke-test-hudhud-2026}"
post "/api/v1/auth/register" \
  "{\"name\":\"Smoke Test\",\"email\":\"$SMOKE_EMAIL\",\"password\":\"$SMOKE_PASSWORD\"}" \
  "201,409" ''
post "/api/v1/auth/login" \
  "{\"email\":\"$SMOKE_EMAIL\",\"password\":\"$SMOKE_PASSWORD\"}" \
  "200" '"token":"'
post "/api/v1/auth/login" \
  "{\"email\":\"$SMOKE_EMAIL\",\"password\":\"salah-$SMOKE_PASSWORD\"}" \
  "401" ''

# Gamifikasi: tanpa token harus 401; dengan token akun uji harus 200.
# Hanya GET (akun uji tidak mengirim XP, jadi tidak ikut papan Liga sebenarnya).
code=$(curl -sS -m 20 -o /dev/null -w '%{http_code}' "$BASE/api/v1/league" 2>&1) || true
if [ "$code" = "401" ]; then echo "OK   /api/v1/league tanpa token (401)"; else echo "FAIL /api/v1/league tanpa token -> $code (harap 401)"; fail=1; fi
TOKEN=$(curl -sS -m 20 -H 'Content-Type: application/json' -X POST \
  --data "{\"email\":\"$SMOKE_EMAIL\",\"password\":\"$SMOKE_PASSWORD\"}" \
  "$BASE/api/v1/auth/login" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
# Dengan token pengguna biasa, CMS tetap harus ditolak.
code=$(curl -sS -m 20 -o /dev/null -w '%{http_code}' -X POST -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' --data '{}' "$BASE/api/v1/cms/doa" 2>&1) || true
if [ "$code" = "401" ] || [ "$code" = "503" ]; then echo "OK   /api/v1/cms/doa token pengguna ($code)"; else
  echo "FAIL /api/v1/cms/doa token pengguna -> $code (harap 401)"; fail=1; fi
for path in /api/v1/progress /api/v1/league; do
  body=$(curl -sS -m 20 -w '\n%{http_code}' -H "Authorization: Bearer $TOKEN" "$BASE$path" 2>&1) || true
  code="${body##*$'\n'}"
  if [ "$code" = "200" ] && grep -q '"tier_name"' <<<"$body"; then echo "OK   $path (login)"; else
    echo "FAIL $path (login) -> HTTP $code"; echo "${body%$'\n'*}" | head -c 500; echo; fail=1; fi
done

exit $fail
