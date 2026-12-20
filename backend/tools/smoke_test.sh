#!/usr/bin/env bash
# Smoke test Worker yang sudah ter-deploy.
# Pemakaian: bash tools/smoke_test.sh https://marbot-api.<subdomain>.workers.dev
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

# path                         teks yang wajib ada di respons
check "/"                       '"status":"online"'
check "/api/v1/quran/surah"     ''
check "/api/v1/doa/category"    ''
check "/api/v1/waktusolat"      ''

exit $fail
