# ci/wine/prefix.sh: sourced by every Wine test (2026-11-29: a Wine prefix is ~0.5 GB of scratch, rebuilt by
# wineboot in about a minute; runs that kept theirs filled a disk). `wine_prefix <name>` exports WINEPREFIX as a new
# empty folder under $WINE_PREFIX_ROOT (default: $RUNNER_TEMP on a CI runner, else ~/tmp/ghostty-kit-wine), never
# under the results folder, and remembers it. When the script ends (pass, fail, or TERM/INT/HUP, as `timeout` sends)
# each remembered prefix's wineserver is stopped and the folder removed. KEEP_PREFIX=1 keeps them, to debug a failure
# (say so, and remove them after). The results (logs, screenshots, verdicts) stay in the test's <out dir>.
_wine_prefixes=()
wine_prefix() {
	local root=${WINE_PREFIX_ROOT:-${RUNNER_TEMP:-$HOME/tmp}/ghostty-kit-wine}
	mkdir -p "$root" || return 1
	WINEPREFIX=$(mktemp -d "$root/$1.XXXXXX") || return 1
	rmdir "$WINEPREFIX" # a unique name; the folder is wineboot's to create (the tests' `[ -d ] || wineboot -i`)
	export WINEPREFIX
	_wine_prefixes+=("$WINEPREFIX")
}
_wine_prefix_cleanup() {
	local p
	[ ${#_wine_prefixes[@]} = 0 ] && return 0
	if [ "${KEEP_PREFIX:-0}" = 1 ]; then echo "# KEEP_PREFIX=1: kept ${_wine_prefixes[*]}" >&2; return 0; fi
	for p in "${_wine_prefixes[@]}"; do
		WINEPREFIX=$p wineserver -k 2> /dev/null
		WINEPREFIX=$p timeout 20 wineserver -w 2> /dev/null
		rm -rf -- "$p"
	done
}
trap _wine_prefix_cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
trap 'exit 129' HUP
