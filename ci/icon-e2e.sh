#!/usr/bin/env bash
# ci/icon-e2e.sh <ghostty.exe> <out> (lane A's icon-e2e.v1, 2026-11-29): Ghostty's icon on REAL Windows (Git Bash on a CI runner, the
# release package). The taskbar, Alt+Tab, the Start menu and Explorer show the exe's first icon.
#   1. ExtractIconExW(ghostty.exe) counts at least one icon (`ghostty +doctor`'s "✅ icon: in the exe (N)")
#   2. the main window: the class's big and small icon and the window's own big and small (WM_SETICON), from the
#      test pipe's "list" ("icon": {"class","class_small","big","small"})
# A build before 20261128.5 fails both. Prints one line per check, then PASS or FAIL (n); exits with the fail count.
set -u
exe=$1 out=$2; mkdir -p "$out"
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' GHOSTTY_BATCH=1 GHOSTTY_TEST_CONTROL=1
fails=0
fact() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (got '$2', want '$3')"; fails=$((fails+1)); fi; }
ctl() { timeout 30 "$exe" --ctl "$1" 2> /dev/null | tr -d '\r'; }
"$exe" +doctor < /dev/null > "$out/doctor.txt" 2>&1
tr -d '\r' < "$out/doctor.txt" | grep 'icon:' | sed 's/^/#    /'
fact "1. ExtractIconExW finds Ghostty's icon in the exe" "$(tr -d '\r' < "$out/doctor.txt" | grep -c '✅ icon: in the exe')" 1
"$exe" > "$out/ghostty.log" 2>&1 & pid=$!
for _ in $(seq 60); do sleep 1; ctl '{"cmd":"hello"}' | grep -q '"ok":true' && break; done; sleep 2
ctl '{"cmd":"list"}' > "$out/list.json"
icon=$(python -c 'import json,sys; w=json.load(open(sys.argv[1],encoding="utf-8"))["windows"][0]; i=w.get("icon") or {}; print(" ".join(k for k in ("class","class_small","big","small") if i.get(k)) or "none")' "$out/list.json" 2> /dev/null || echo none)
fact "2. the main window's icons (class big/small, own big/small)" "$icon" "class class_small big small"
taskkill //F //IM ghostty.exe > /dev/null 2>&1 || kill $pid 2> /dev/null; sleep 1
[ $fails = 0 ] && echo PASS || echo "FAIL ($fails)"
exit $fails
