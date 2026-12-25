# scripts/argv-exact.py — run a program with a command line of exactly N
# bytes (v1.5.3).
#
#   python3 -I scripts/argv-exact.py BIN N [FLAG ...]
#
# N counts what the kernel hands over: every argument, BIN included, plus
# one NUL each. The padding is TEXT arguments after the flags.
#
# Used by robustness-check.sh and observe-check.sh for the one length
# cmdit refuses as unreadable: exactly 2 MiB (2097152 bytes), which a
# stdlib before cyrius 6.7.12 also answered for anything longer.
#
# This process becomes BIN, so stdin, stdout, stderr and the exit code are
# the program's own. Exit 77 when the machine cannot carry such a command
# line: ARG_MAX is a quarter of the stack limit, so that limit has to be
# raised, and a hard limit may forbid it.
import os, resource, sys

binary, total, flags = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
argv = [binary] + flags
need = total - sum(len(os.fsencode(a)) + 1 for a in argv)
while need > 0:
    n = min(need, 100000)            # one argument: at most 128 KiB
    argv.append("x" * (n - 1))
    need -= n
assert need == 0, "BIN and the flags are already longer than N"
inf = resource.RLIM_INFINITY
try:
    resource.setrlimit(resource.RLIMIT_STACK, (inf, inf))
    os.execv(binary, argv)
except (OSError, ValueError) as e:
    print("argv-exact: cannot run a %d-byte command line: %s" % (total, e), file=sys.stderr)
    sys.exit(77)
