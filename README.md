# anuenue

> **ānuenue** — Hawaiian for *rainbow*. Stdin → stdout rainbow-tint pipe filter.
> The Cyrius-native `lolcat`.

Pure pipe-filter: no file I/O, no network, no fork/exec. Tints each grapheme cluster along an HSV cycle, emits ANSI escapes via [`darshana`](https://github.com/MacCracken/darshana), and gets out of the way.

## Quick Start

```sh
cyrius deps                                  # resolve sibling deps (darshana, sakshi, agnostik)
cyrius build src/main.cyr build/anuenue      # build (add CYRIUS_DCE=1 for release)
cyrius test                                  # [build].test + tests/*.tcyr
sh scripts/golden-check.sh                   # determinism + NO_COLOR equivalence
sh scripts/animate-smoke.sh                  # animation structural guard
cyrius fuzz                                  # eight harnesses, ~1.79M assertions
```

## Usage

```sh
./build/anuenue AGNOS                          # positional-text: rainbow argv + exit (no pipe; agnos-friendly)
echo "AGNOS" | ./build/anuenue                 # one-shot rainbow tint (pipe filter)
echo "AGNOS" | ./build/anuenue -s 100          # deterministic seed (testing / scripts)
echo "AGNOS" | ./build/anuenue -p 13           # bigger phase step per character
echo "日本AGNOS" | ./build/anuenue             # UTF-8 grapheme-aware (one phase per glyph)
iam | ./build/anuenue                          # rainbow system-info splash
bnrmr "AGNOS" | ./build/anuenue                # rainbow banner
cat poem.txt | ./build/anuenue -a              # animated (-d <s> / -S <speed>)
echo "AGNOS" | NO_COLOR=1 ./build/anuenue      # byte-identical passthrough
./build/anuenue --color=256                    # quantize to xterm 256-cube
./build/anuenue --force-color | tee motd.ansi  # keep colour through a non-TTY pipe
./build/anuenue --version                      # anuenue X.Y.Z
./build/anuenue --help                         # full flag surface
```

### Flags (v1.0 — frozen)

| Short | Long              | Arg      | Effect |
|-------|-------------------|----------|--------|
| `-h`  | `--help`          | —        | Usage to stderr, exit 0 |
| `-V`  | `--version`       | —        | `anuenue X.Y.Z\n` to stdout, exit 0 |
| `-p`  | `--freq <N>`      | int      | Phase step per cluster (default 7) |
| `-s`  | `--seed <N>`      | int      | Starting hue phase (deterministic) |
| `-F`  | `--offset <N>`    | int      | Additive phase offset (Ruby-lolcat compat) |
| `-a`  | `--animate`       | —        | Buffer input, repaint with phase shift per frame (a block taller than the terminal is drawn once) |
| `-d`  | `--duration <N>`  | int      | Animation duration in seconds (0 = until SIGINT) |
| `-S`  | `--speed <N>`     | int      | Animation phase advance per frame (default 1) |
| `-n`  | `--no-color`      | —        | Force MONO passthrough (byte-identical to `cat`, less any no-colour markers) |
| `-C`  | `--force-color`   | —        | Emit colour even when stdout isn't a TTY |
| `-c`  | `--color <mode>`  | str      | `auto` / `24bit` / `256` / `16` / `none` |

Colour codes already in the input (`ls --color=always | anuenue`) are replaced by
the rainbow on every colouring route; `--no-color` / `NO_COLOR` pass them through
untouched (v1.4.5).

To keep part of its output out of the rainbow, a producer brackets it with
`ESC _ anuenue:off ESC \` … `ESC _ anuenue:on ESC \` (v1.5.0). The span passes
through exactly as written, the producer's own colours included, and the rainbow
picks up after it where it left off. Terminals ignore the markers when anuenue
is not in the pipe — see [ADR 0006](docs/adr/0006-no-colour-spans.md) and
[`docs/examples/10-no-colour-span.sh`](docs/examples/10-no-colour-span.sh).

**Colour-mode priority chain**: `--color` → `--no-color` → `NO_COLOR` env → stdout-not-TTY (unless `--force-color`) → `COLORTERM` → `TERM`.

### UTF-8 / grapheme behavior

Cycle advances per *cluster*, not per byte. CJK / combining diacritics / ZWJ emoji sequences / regional-indicator flag pairs all get one phase advance each. Invalid UTF-8 → graceful per-byte cycling (never panics, never over-reads). See [ADR 0003](docs/adr/0003-grapheme-cluster-cycling.md) for the practical-subset classifier design + the Hangul / Devanagari / tag-sequence trade-offs.

## Why a Cyrius-native lolcat?

`lolcat` exists in every Linux distro as a `gem install lolcat` / `apt install lolcat` afterthought. In AGNOS, the rainbow filter is **first-party** — sovereign-stack, no Ruby runtime, capability-bounded, UTF-8 grapheme-aware (a thing the Ruby implementation got wrong for years), pinned and dogfooded alongside the rest of the userland.

It's also the founder of the **pipe-decorator family** in AGNOS userland — stdin → stdout aesthetic / transform filters, distinct from the terminal-aesthetics quintet (`cmdrs` / `darshini` / `iam` / `bnrmr` / `hapi`) which produce their own output.

## Project Status

**v1.0.0 — GA.** Public API contract frozen for the v1.x line. The flag surface above, exit codes, capability surface, and output shape are stable; sandhi bumps within v1.x update internal helpers without breaking the contract. See [`docs/development/roadmap.md`](docs/development/roadmap.md) for the forward plan (the v1.6.0 slot and the trigger-gated items, including the two open v1.0 acceptance items), and [`docs/development/state.md`](docs/development/state.md) for the live snapshot.

### Quality bar at v1.5.3

- **608** unit assertions across 75 groups (`cyrius test`)
- **10** golden fixture + equivalence checks (`scripts/golden-check.sh`)
- **17** animation structural assertions (`scripts/animate-smoke.sh`)
- **27** observability + pipe-purity checks (`scripts/observe-check.sh`), including
  stdout byte-equality across 144 corpus × colour-mode × verbosity combinations
  and one stderr line per failure
- **85** robustness checks (`scripts/robustness-check.sh`): UTF-8 carry across the
  read-chunk boundary, byte preservation under malformed UTF-8 (all 256 byte
  values, overlongs, surrogates), argv at both i64 extremes, both SIGPIPE
  dispositions, a non-blocking stdin, and the argv states cmdit 1.2.4 parsed
  clean (`--bool=value`, an unreadable command line, >128 positionals), flags
  and `NO_COLOR` read with no file descriptor to spare, a
  command line over 2 MiB parsed whole to its last flag, parse-error lines
  that echo argv sanitized and bounded, no escape-copy scratch byte ever
  reaching stdout, a stalled non-blocking peer costing no CPU, animation
  keeping every byte, the input's colour codes stripped on the colour routes
  (never on MONO), no-colour spans — intact, reset at both ends, the phase
  paused, the routes agreeing at span edges, 100 000 empty spans inside the
  line buffer — and the three routes agreeing on the phase of an extender
  after an LF, and of a byte carried to the end after a ZWJ
- **1,790,016** fuzz assertions per run across 8 harnesses (`cyrius fuzz`)
- **0** HIGH+ security audit findings open — seven audits, latest
  [`docs/audit/2026-10-15-v150-delta.md`](docs/audit/2026-10-15-v150-delta.md) (its one HIGH was caught before
  release); no guard recorded as unproven
- **35** PTY checks (animation on sized terminals, no-colour spans and lines
  that start with a combining mark included,
  played into a terminal model) + **20** signal/pacing + **23** allocation-failure + **18**
  fault-injection checks (`scripts/pty-check.sh`, `scripts/signal-check.sh`,
  `scripts/allocfail-check.sh`, `scripts/fault-check.sh` — the last injects
  syscall faults under gdb and gates the per-route syscall surface)
- **8** checks of the agnos build (`scripts/agnos-check.sh`): CI builds it; on a
  machine with [mirshi](https://github.com/MacCracken/mirshi) the script also runs
  it (colour on a file, a pipe and a terminal, animation on a sized terminal)
- **Binary** tracked every release, **not capped** — see
  [`state.md` § Binary](docs/development/state.md#binary)
- **Perf**: v1.5.3 takes 21–38 % less CPU time than v1.5.2 in the colour modes and 5–14 % less in MONO, head to head on a busy host; the last figure from a quiet one is v1.5.2's 15.2–15.4 ns/byte ASCII no-LF — see [`docs/benchmarks.md`](docs/benchmarks.md) (M5 acceptance ≤60)
- **0** `cyrius lint` warnings, 0 untracked deferrals; `cyrius audit` clean

### Diagnostics

`-v` / `--verbose` and `--log-level=<off|fatal|error|warn|info|debug|trace>`
emit structured [sakshi](https://github.com/MacCracken/sakshi) records — resolved
config, the colour mode **and the branch that chose it**, the dispatch route,
byte counts, and an enclosing span with elapsed time. Failures carry
[agnostik](https://github.com/MacCracken/agnostik) error kinds and codes.

Everything goes to **stderr**. stdout carries the rainbow and nothing else at
every verbosity, so this holds byte-for-byte:

```sh
diff <(iam | anuenue) <(iam | anuenue -v 2>/dev/null)   # always empty
```

Logging is off by default — a pipe filter is silent until asked.

```
$ echo AGNOS | anuenue --color=24bit -v 2>&1 >/dev/null
[...] [ENTER] anuenue
[...] [DEBUG] anuenue version=anuenue 1.2.1
[...] [DEBUG] config phase-step=7
[...] [DEBUG] colour mode resolved mode=24bit
[...] [DEBUG] colour mode resolved reason=--color override
[...] [DEBUG] dispatch route=filter
[...] [INFO]  complete bytes-in=6
[...] [EXIT]  anuenue (270557ns)
```

### Dependencies (pinned for v1.x)

| Dep | Tag | Role |
|-----|-----|------|
| [`darshana`](https://github.com/MacCracken/darshana) | 1.8.1 | ANSI escape primitives + the animation exit-signal fd (frozen v1.0 API) |
| [`cmdit`](https://github.com/MacCracken/cmdit) | 1.5.3 | CLI / argument parsing (getopt-long) |
| [`sakshi`](https://github.com/MacCracken/sakshi) | stdlib (2.7.1 in cyrius 6.7.24) | Errors / tracing (first-party-standards-required); a stdlib module, so it follows the toolchain pin |
| [`agnostik`](https://github.com/MacCracken/agnostik) | 2.0.1 | Shared Result / Error shapes |
| Cyrius toolchain | 6.7.24 | `cyrius.cyml [package].cyrius` |

## Documentation

- [`CLAUDE.md`](CLAUDE.md) — durable rules for working in this repo (Claude Code or human)
- [`docs/development/roadmap.md`](docs/development/roadmap.md) — forward plan: the v1.6.0 slot and the trigger-gated items
- [`docs/development/state.md`](docs/development/state.md) — current state (volatile)
- [`docs/adr/`](docs/adr/) — architecture decision records (`0001` pipe-purity, `0002` HSV-inline, `0003` grapheme-cluster cycling, `0004` stderr-only observability, `0005` display width for animation, `0006` no-colour spans)
- [`docs/guides/getting-started.md`](docs/guides/getting-started.md) — build / run / develop
- [`docs/guides/integrating-anuenue.md`](docs/guides/integrating-anuenue.md) — downstream-consumer integration manual
- [`docs/examples/`](docs/examples/) — ten runnable shell examples covering the full flag surface
- [`docs/audit/`](docs/audit/) — audit reports (v1.0 baseline 2026-05-22; latest the 2026-10-15 v1.5.0 delta)
- [`docs/benchmarks.md`](docs/benchmarks.md) — per-byte overhead trend across releases
- [`CHANGELOG.md`](CHANGELOG.md) — release log (Keep a Changelog format)

## Standards

This project follows the AGNOS [First-Party Standards](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/first-party-standards.md) and [First-Party Documentation](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/first-party-documentation.md). It is part of the [agnosticos](https://github.com/MacCracken/agnosticos) genesis-repo's userland.

## License

GPL-3.0-only
