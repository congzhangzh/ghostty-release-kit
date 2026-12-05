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
# The icon fonts this Windows has (Windows 11 has both; a Windows Server runner may have neither):
# with one, exactly the four items have an icon; with none, no item has one (no broken glyph).
fonts=$(reg query 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts' 2> /dev/null | tr -d '\r' | grep -oiE 'Segoe (Fluent Icons|MDL2 Assets)' | sort -u | paste -sd, -)
echo "#    icon fonts here: ${fonts:-none}"
want=$([ -n "$fonts" ] && echo "4112 4144 4160 8224" || echo none)
# ROUNDS fresh starts (default 3): the same four every time, not a start that happens to pass
# (run 46205964047 had two of the four on x64, run 46202964812 none).
# Each start has a deadline (START_S, default 120 s): a Ghostty that hangs is killed and the check fails at once,
# with its last pipe reply and its log's tail, instead of holding the job (release 20261205.3's x64 run hung here).
for r in $(seq "${ROUNDS:-3}"); do
  "$exe" > "$out/ghostty-$r.log" 2>&1 & pid=$!
  ( sleep "${START_S:-120}"; echo "TIMEOUT" > "$out/timeout-$r"; taskkill //F //T //IM ghostty.exe > /dev/null 2>&1 ) & guard=$!
  last=none
  for _ in $(seq 60); do sleep 1; last=$(ctl '{"cmd":"hello"}'); grep -q '"ok":true' <<< "$last" && break; [ -e "$out/timeout-$r" ] && break; done; sleep 2
  [ -e "$out/timeout-$r" ] || ctl '{"cmd":"menu"}' > "$out/menu-$r.json"
  kill $guard 2> /dev/null; wait $guard 2> /dev/null
  taskkill //F //T //IM ghostty.exe > /dev/null 2>&1 || kill $pid 2> /dev/null
  if [ -e "$out/timeout-$r" ] || [ ! -s "$out/menu-$r.json" ]; then
    echo "FAIL start $r: no menu within ${START_S:-120} s; last hello reply: ${last:-none}"
    echo "#    its log's last lines:"; tail -n 20 "$out/ghostty-$r.log" | tr -d '\r' | sed 's/^/#    /'
    exit 1
  fi
  sleep 2
  got=$(${PY:-python} -I -c '
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
items = m.get("items") or m.get("menu") or []
print(" ".join(sorted((str(i["id"]) for i in items if i.get("icon")), key=int)) or "none")' "$out/menu-$r.json" 2>&1)
  # The four items' bitmap handles, as evidence: a real one may be sign-extended (0xffffffff8...), which
  # a signed compare in the test pipe once reported as no icon (fixed in 2d7a778d4).
  ${PY:-python} -I -c '
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
items = m.get("items") or m.get("menu") or []
print("#    start %s: " % sys.argv[2] + " ".join("%s=%s%s" % (i["id"], i.get("bitmap", "?"), "" if i.get("icon") else "(no)") for i in items if i["id"] in (4112, 4144, 4160, 8224)))' "$out/menu-$r.json" "$r" 2>&1
  fact "start $r: items with an icon (want: $want)" "$got" "$want"
done
[ $fails = 0 ] && echo PASS || echo "FAIL ($fails)"
exit $fails
