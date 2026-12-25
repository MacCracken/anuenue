#!/bin/sh
# agnos-check.sh — the agnos build, and the two answers only it gives.
#
# v1.5.3. anuenue has built for agnos since v1.1.0 with no gate on it. Two
# places in the source ask the terminal a question agnos could not answer
# per descriptor before kernel 1.57.13, and both had kept the old arm:
# `anuenue TEXT > file` wrote its escapes into the file, and an animation
# wider than the console scrolled a copy of itself on every frame.
#
#   1. `cyrius build --agnos` succeeds.
#   2. Colour: a file and a pipe get plain text, --force-color still
#      colours, a terminal gets 24-bit colour.
#   3. Animation on a sized terminal: a wrapped line re-anchors exactly, and
#      a block taller than the terminal is drawn once (the same model as
#      pty-check.sh gate 5). Into a file the climb is the line count.
#   Every run of 2 and 3 must exit 0 as well.
#
# 2 and 3 run the agnos binary under mirshi, which translates agnos
# syscalls on Linux: $MIRSHI, or ../mirshi/build/mirshi. Without one (CI
# has none) they are skipped and only the build is checked. They are also
# skipped under a mirshi that cannot run tests/probes/mirshi-probe.cyr. Once
# that has run, an anuenue that does not is a FAIL.
#
# Usage:
#   sh scripts/agnos-check.sh
#   MIRSHI=/path/to/mirshi sh scripts/agnos-check.sh

set -eu

MIRSHI="${MIRSHI:-../mirshi/build/mirshi}"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT INT TERM

FAIL=0
ok()   { echo "  ok: $1"; }
bad()  { echo "  FAIL: $1"; FAIL=1; }
skip() { echo "  SKIP: $1"; }
finish() {
    echo
    if [ "$FAIL" -eq 0 ]; then echo "agnos-check: PASS"; exit 0; fi
    echo "agnos-check: FAIL"; exit 1
}

echo "[agnos-check] the agnos build"
mkdir -p "$WORK/root/bin"
AGN="$WORK/root/bin/anuenue"
if CYRIUS_DCE=1 cyrius build --agnos src/main.cyr "$AGN" > "$WORK/build.log" 2>&1; then
    ok "cyrius build --agnos: $(wc -c < "$AGN" | tr -d ' ') bytes"
else
    bad "cyrius build --agnos failed"; tail -n 5 "$WORK/build.log"
    finish
fi

echo "[agnos-check] what the agnos binary writes, under mirshi"
if [ ! -x "$MIRSHI" ]; then
    skip "no mirshi at $MIRSHI — the agnos binary was built, not run"
    finish
fi
if ! command -v script >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1; then
    skip "script(1) or python3 unavailable — the agnos binary was built, not run"
    finish
fi

# Does this mirshi run an agnos program at all? Asked with one that is not
# anuenue, so that an anuenue which does not run cannot pass as a skip.
PROBE="$WORK/root/bin/mirshi-probe"
if ! cyrius build --agnos tests/probes/mirshi-probe.cyr "$PROBE" > "$WORK/build.log" 2>&1; then
    bad "the mirshi probe failed to build"; tail -n 5 "$WORK/build.log"
    finish
fi
rc=0
timeout 20 "$MIRSHI" --root "$WORK/root" "$PROBE" > "$WORK/probe" 2>/dev/null || rc=$?
if [ "$rc" -ne 7 ] || [ "$(cat "$WORK/probe")" != "mirshi-probe" ]; then
    skip "$MIRSHI does not run agnos programs here (its probe: exit $rc) — the agnos binary was built, not run"
    finish
fi

# mirshi prints its own notices on stderr, so stderr is not part of a check.
# A crash in the program is exit 139 here, a hang 124.
printf '#!/bin/sh\nexec timeout 20 "%s" --root "%s" "%s" "$@" 2>/dev/null\n' \
    "$MIRSHI" "$WORK/root" "$AGN" > "$WORK/run"
chmod +x "$WORK/run"
printf 'hi\n' > "$WORK/plain"
rc=0; "$WORK/run" --version > "$WORK/version" || rc=$?
if [ "$rc" -ne 0 ] || ! grep -q '^anuenue ' "$WORK/version"; then
    bad "the agnos binary does not run: --version exits $rc and prints '$(head -c 80 "$WORK/version")'"
    finish
fi
if timeout 20 "$MIRSHI" --root "$WORK/root" "$AGN" hi 2>&1 > /dev/null | grep -q 'ENOSYS agnos#110'; then
    skip "this mirshi has no fd_kind (1.12.1 or later is needed)"
    finish
fi

rc=0; "$WORK/run" hi > "$WORK/file" || rc=$?
if [ "$rc" -eq 0 ] && cmp -s "$WORK/file" "$WORK/plain"; then
    ok "TEXT > file is plain"
else
    bad "TEXT > file: exit $rc, wrote $(od -An -c "$WORK/file" | head -n 1)"
fi
{ rc=0; "$WORK/run" < "$WORK/plain" || rc=$?; echo "$rc" > "$WORK/pipe.rc"; } | cat > "$WORK/pipe"
rc=$(cat "$WORK/pipe.rc")
if [ "$rc" -eq 0 ] && cmp -s "$WORK/pipe" "$WORK/plain"; then
    ok "the filter into a pipe is plain"
else
    bad "the filter into a pipe: exit $rc, wrote $(od -An -c "$WORK/pipe" | head -n 1)"
fi
rc=0; "$WORK/run" -C hi > "$WORK/forced" || rc=$?
if [ "$rc" -eq 0 ] && grep -aq '\[38;2;' "$WORK/forced"; then
    ok "--force-color still colours a file"
else
    bad "--force-color into a file: exit $rc, wrote $(od -An -c "$WORK/forced" | head -n 1)"
fi
rc=0; script -qec "$WORK/run hi" /dev/null < /dev/null > "$WORK/tty" 2>&1 || rc=$?
if [ "$rc" -eq 0 ] && grep -aq '\[38;2;' "$WORK/tty"; then
    ok "a terminal gets 24-bit colour"
else
    bad "TEXT on a terminal: exit $rc, wrote $(od -An -c "$WORK/tty" | head -n 1)"
fi

python3 -I - "$WORK" <<'PYEOF'
import sys
w = sys.argv[1]
open(w + "/wide.in", "w").write(("w" * 200 + "\n") * 3)
open(w + "/tall.in", "w").write("".join("row %d\n" % i for i in range(40)))
PYEOF
# name input rows cols expect(anim|once)
for _case in "a wrapped line:wide:24:80:anim" "a block taller than the terminal:tall:24:80:once"; do
    IFS=:; set -- $_case; unset IFS
    rc=0
    script -qec "stty rows $3 cols $4; $WORK/run -a -d 1 -i 150 < $WORK/$2.in" /dev/null \
        < /dev/null > "$WORK/sized.out" 2>&1 || rc=$?
    _m=$(python3 -I scripts/term-model.py "$3" "$4" "$WORK/sized.out")
    _fr=$(printf '%s' "$_m" | sed -n 's/.*frames=\([0-9]*\).*/\1/p')
    _s1=$(printf '%s' "$_m" | sed -n 's/.*scrolled_first=\([0-9]*\).*/\1/p')
    _st=$(printf '%s' "$_m" | sed -n 's/.*scrolled_total=\([0-9]*\).*/\1/p')
    _oc=$(printf '%s' "$_m" | sed -n 's/.*overclimb=\([0-9]*\).*/\1/p')
    if [ "$rc" -ne 0 ]; then
        bad "$1 ($3x$4): exit $rc"
    elif [ -z "$_fr" ]; then
        bad "$1 ($3x$4): the model read nothing — '$_m'"
    elif [ "$_st" -ne "$_s1" ] || [ "$_oc" -ne 0 ]; then
        bad "$1 ($3x$4): $((_st - _s1)) rows scrolled after the first of $_fr frames, $_oc climbed too far"
    elif [ "$5" = "anim" ] && [ "$_fr" -gt 1 ]; then
        ok "$1 ($3x$4): $_fr frames, nothing scrolled after the first"
    elif [ "$5" = "once" ] && [ "$_fr" -eq 1 ]; then
        ok "$1 ($3x$4): drawn once"
    else
        bad "$1 ($3x$4): $_fr frames, expected $5"
    fi
done
# Into a file the climb is the line count, though the terminal around it has
# a size: three lines, "\033[3A", not the nine rows they fill on 80 columns.
rc=0
script -qec "stty rows 24 cols 80; $WORK/run -a -C -d 2 -i 200 < $WORK/wide.in > $WORK/anim.file" \
    /dev/null < /dev/null > /dev/null 2>&1 || rc=$?
_ups=$(LC_ALL=C grep -a -o "$(printf '\033')\[[0-9]*A" "$WORK/anim.file" | sort -u | tr -d '\033\n')
if [ "$rc" -eq 0 ] && [ "$_ups" = "[3A" ]; then
    ok "an animation into a file climbs by lines, not by the terminal's rows"
else
    bad "an animation into a file: exit $rc, climbs '$_ups' (want '[3A')"
fi
finish
