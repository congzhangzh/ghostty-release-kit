#!/usr/bin/env bash
# ci/upright-check.sh <ghostty.exe> <out> [present...] (2026-12-16): the picture is the right way up. A fresh window has its
# text (the shell's banner and prompt) at the top and nothing below: a picture of the pane has text pixels in its upper half
# and none from there to 85% down (the taskbar may cover the rest on the screen). A change of the core's row order once drew
# the terminal upside down, and no check of the text itself saw it. One start per present path (default: readback dxgi).
# Two pictures: the window's own contents (print-pane.ps1, real Windows) and the screen (the test pipe's screenshot; on a
# fresh windows-11-arm runner Windows' setup screen covers it). One that shows the text at the top is enough: upside down,
# neither does. Real Windows (Git Bash) or Wine (WINEPREFIX set, inside xvfb-run). Prints ok/FAIL lines, then PASS or
# FAIL (n); exits with the fail count.
set -u
exe=$1 out=$2; shift 2; mkdir -p "$out"; out=$(cd "$out" && pwd); here=$(cd "$(dirname "$0")" && pwd)
export GHOSTTY_BATCH=1 GHOSTTY_WHATSNEW=off GHOSTTY_TEST_CONTROL=1 GHOSTTY_LOG=stderr MSYS_NO_PATHCONV=1
W=${WINEPREFIX:+wine}; fails=0
[ $# -gt 0 ] || set -- readback dxgi
ctl() { timeout 30 $W "$exe" --ctl "$1" 2> /dev/null | tr -d '\r'; }
stop() { if [ -n "$W" ]; then wine taskkill /f /im ghostty.exe; else taskkill /F /T /IM ghostty.exe; fi > /dev/null 2>&1; }
look() { # <picture.json>: its verdict, the numbers on stderr
  ${PY:-python3} -I -c '
import base64, collections, json, sys
s = json.load(sys.stdin)
w, h, d = s["width"], s["height"], base64.b64decode(s["data"])
px = [d[i:i + 3] for i in range(0, w * h * 4, 4)]
bg = collections.Counter(px).most_common(1)[0][0]
far = lambda a: sum(abs(x - y) for x, y in zip(a, bg)) > 150
rows = [y for y in range(h) if sum(far(a) for a in px[y * w:(y + 1) * w]) >= 3]
up, low = sum(y < h // 2 for y in rows), sum(h // 2 <= y < h * 85 // 100 for y in rows)
print("#    %s: %dx%d, rows with text: %d above, %d below the middle (to 85%%)" % (sys.argv[1], w, h, up, low), file=sys.stderr)
print("upright" if up and not low else "no text at the top: upside down, blank or covered" if not up else "text or another window below")' \
    "$(basename "$1" .json)" < "$1"; }
for p in "$@"; do
  stop; sleep 1; GHOSTTY_PRESENT=$p $W "$exe" > "$out/ghostty-$p.log" 2>&1 &
  for _ in $(seq 60); do sleep 1; ctl '{"cmd":"hello"}' | grep -q '"ok":true' && break; done; sleep 5
  got=
  if [ -z "$W" ]; then
    powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$here/print-pane.ps1")" "$(cygpath -w "$out/window-$p.json")" 2>&1 | head -5
    got=$(look "$out/window-$p.json")
  fi
  if [ "$got" != upright ]; then
    ctl '{"cmd":"screenshot","target":"pane","format":"rgba"}' > "$out/screen-$p.json"; was=$got; got=$(look "$out/screen-$p.json")
    [ "$got" = upright ] || got="${was:+window: $was; }screen: $got"
  fi
  if [ "$got" = upright ]; then echo "ok   $p: the text is at the top"; else echo "FAIL $p: $got"; fails=$((fails + 1)); fi
done
stop
[ $fails = 0 ] && echo PASS || echo "FAIL ($fails)"
exit $fails
