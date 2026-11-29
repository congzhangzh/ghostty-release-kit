#!/usr/bin/env bash
# ci/menuicons-check.sh <ghostty.exe> <out> (from lane A's menuicons-test.v1, 2026-11-28): on REAL Windows, the window
# menu's items that the macOS app gives an icon (About 4112, Open config 4144, Reload config 4160, Font > Reset size
# 8224) have one, drawn from Windows' own icon font (Segoe Fluent Icons, else Segoe MDL2 Assets), with no test
# variable set; where Windows has neither font (some Server runners), no item has one. Wine has neither font. Through the test pipe's "menu" (each item's
# "icon"). Prints ok/FAIL lines, then PASS or FAIL (n); exits with the fail count.
set -u
exe=$1 out=$2; mkdir -p "$out"
export GHOSTTY_BATCH=1 GHOSTTY_TEST_CONTROL=1 MSYS_NO_PATHCONV=1
unset GHOSTTY_TEST_ICON_FONT
fails=0
fact() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (got '$2', want '$3')"; fails=$((fails+1)); fi; }
ctl() { timeout 30 "$exe" --ctl "$1" 2> /dev/null | tr -d '\r'; }
"$exe" > "$out/ghostty.log" 2>&1 & pid=$!
for _ in $(seq 60); do sleep 1; ctl '{"cmd":"hello"}' | grep -q '"ok":true' && break; done; sleep 2
ctl '{"cmd":"menu"}' > "$out/menu.json"
taskkill //F //PID "$(cat /proc/$pid/winpid 2> /dev/null || echo $pid)" > /dev/null 2>&1 || kill $pid 2> /dev/null
taskkill //F //IM ghostty.exe > /dev/null 2>&1
got=$(${PY:-python} -I -c '
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
items = m.get("items") or m.get("menu") or []
print(" ".join(sorted((str(i["id"]) for i in items if i.get("icon")), key=int)) or "none")' "$out/menu.json" 2>&1)
# The icon fonts this Windows has (Windows 11 has both; a Windows Server runner may have neither):
# with one, exactly the four items have an icon; with none, no item has one (no broken glyph).
fonts=$(reg query 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts' 2> /dev/null | tr -d '\r' | grep -oiE 'Segoe (Fluent Icons|MDL2 Assets)' | sort -u | paste -sd, -)
echo "#    icon fonts here: ${fonts:-none}"
if [ -n "$fonts" ]; then
  fact "the four items have an icon (4112 4144 4160 8224), the others none" "$got" "4112 4144 4160 8224"
else
  fact "no icon font on this Windows: no item has an icon" "$got" none
fi
[ $fails = 0 ] && echo PASS || echo "FAIL ($fails)"
exit $fails
