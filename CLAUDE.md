# anuenue — Claude Code Instructions

> **Template**: filled from [example_claude.md](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/example_claude.md). Reference implementation: [cyrius/CLAUDE.md](https://github.com/MacCracken/cyrius/blob/main/CLAUDE.md). Structure per [first-party-documentation § CLAUDE.md](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/first-party-documentation.md#claudemd).
>
> **Core rule**: this file is **preferences, process, and procedures** — durable rules that change rarely. Volatile state (current version, binary size, test count, in-flight work, consumers, verification hosts) lives in [`docs/development/state.md`](docs/development/state.md), bumped every release.

---

## Project Identity

**anuenue** (Hawaiian: ānuenue — *rainbow*) — Cyrius-native rainbow-tint pipe filter. Stdin → stdout per-character HSV cycling. The AGNOS-side `lolcat`.

- **Type**: Binary (pure pipe filter — composes into any shell pipeline)
- **License**: GPL-3.0-only
- **Language**: Cyrius (toolchain pinned in `cyrius.cyml [package].cyrius` — that field is the only source of truth; the current value and its history live in [`docs/development/state.md`](docs/development/state.md#toolchain), never inlined here)
- **Version**: `VERSION` at the project root is the source of truth — do not inline the number here
- **Genesis repo**: [agnosticos](https://github.com/MacCracken/agnosticos)
- **Family**: founder of the **pipe-decorator family** (stdin → stdout aesthetic / transform filters) — see [shared-crates.md § Pipe-decorator family](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/shared-crates.md)
- **Standards**: [First-Party Standards](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/first-party-standards.md) · [First-Party Documentation](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/first-party-documentation.md)
- **Shared crates registry**: [shared-crates.md](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/shared-crates.md)

## Goal

Own the rainbow pipe-filter slot in AGNOS userland. Pure stdin → stdout transform, capability-bounded (no file I/O, no network, no state), composable into MOTD pipelines (`iam | anuenue`, `bnrmr "AGNOS" | anuenue`). darshana owns the ANSI substrate; anuenue owns the HSV phase model and the per-character cycle policy.

## Current State

> Volatile state lives in [`docs/development/state.md`](docs/development/state.md) —
> current version, binary size, test/assertion count, dep pins, in-flight slots,
> consumers, verification hosts. Refreshed every release.
>
> Historical release narrative lives in [`CHANGELOG.md`](CHANGELOG.md).

This file (`CLAUDE.md`) is durable rules.

## Scaffolding

Project was scaffolded with `cyrius init anuenue` on 2026-05-21. **Do not manually create project structure** — use the tools. If a tool is missing something, fix the tool.

## Quick Start

```sh
cyrius deps                              # resolve deps (darshana, cmdit, agnostik; sakshi is stdlib)
cyrius build src/main.cyr build/anuenue  # build
cyrius test                              # [build].test + tests/*.tcyr
cyrius bench tests/anuenue.bcyr          # benchmarks
cyrius lint src/*.cyr                    # static checks
CYRIUS_DCE=1 cyrius build ...            # DCE release build

# Usage:
echo "AGNOS" | ./build/anuenue           # one-shot tint
iam | ./build/anuenue                    # MOTD pipeline
./build/anuenue -a < poem.txt            # animated mode
echo "AGNOS" | ./build/anuenue -v        # diagnostics on stderr (stdout unchanged)
```

## Key Principles

- **Correctness over cleverness** — if it's wrong, the bugs own you
- **Pipe-purity** — no buffering beyond a line in non-animated mode; pure byte streaming. No file I/O. No network. No state on disk.
- **Capability-bounded** — anuenue's surface is stdin/stdout/stderr + argv. That's it. No `open()`, not even for argv since v1.5.3. No `connect()`. No fork/exec.
- **Own the HSV phase model** — darshana emits the ANSI; anuenue owns the *what color, when* logic
- **UTF-8 awareness** — count grapheme clusters not bytes when cycling color phase (Ruby lolcat had bugs here historically; AGNOS gets it right from day one)
- Test after EVERY change, not after the feature is "done"
- ONE change at a time — never bundle unrelated changes
- Programs call their entry function in a bare top-level statement and end in `syscall(SYS_EXIT, r)`, as `src/main.cyr` does. Never a literal `syscall(60, …)`: on agnos 60 is `winsize`, which returns, so the program runs on into the compiler's own ending. That calls `main()` a second time and exits with its result
- Build with `cyrius build`, never raw `cat file | cycc` — the manifest auto-resolves deps and prepends includes
- Every buffer declaration is a contract: `var buf[N]` = N **bytes**, not N entries
- Benchmark before claiming perf — anuenue is in the hot path of every MOTD; per-character overhead matters

## Rules (Hard Constraints)

- **Read the genesis repo's CLAUDE.md first** — [agnosticos/CLAUDE.md](https://github.com/MacCracken/agnosticos/blob/main/CLAUDE.md)
- **Do not commit or push** — the user handles all git operations
- **NEVER use `gh` CLI** — use `curl` to the GitHub API if needed
- Do not add unnecessary dependencies — anuenue's surface is tiny; resist crate creep
- Do not implement ANSI escape generation inline — that belongs in darshana
- Do not implement file I/O paths — anuenue is a pipe filter; `cat file | anuenue` is the file-reading story
- Do not skip tests before claiming changes work
- Do not skip benchmark verification before claiming a perf change
- Do not use `sys_system()` with unsanitized input — command injection risk
- Do not trust external data (stdin bytes, argv) without validation
- Do not use `break` in while loops with `var` declarations — use flag + `continue`
- Do not add Cyrius stdlib includes in individual src files — the manifest resolves them
- Do not hardcode toolchain versions in CI YAML — the `cyrius = "X.Y.Z"` pin in `cyrius.cyml` is the only source of truth
- Do not hand-roll the toolchain install in CI — download the upstream `scripts/install.sh`, then run it with the pin (never `curl … | sh`: a failed download is an empty script, which succeeds). Untarring into `$HOME/.cyrius/{bin,lib}` is the pre-6.5 layout and `cyrius deps` hard-fails on it from 6.5.x
- Do not write diagnostics to stdout, ever — anuenue is a pipe filter. See [ADR 0004](docs/adr/0004-stderr-only-observability.md)

## Process

### P(-1): Hardening (before any new features, and at minor / v1.0 cuts)

1. **Cleanliness** — `cyrius build`, `cyrius lint`, `cyrius audit`; all tests pass
2. **Benchmark baseline** — `cyrius bench`, save CSV for comparison
3. **Internal deep review** — gaps, optimizations, correctness, docs
4. **External research** — domain completeness (other lolcat impls — busyloop, lolcat-c, lolcrab), CVE patterns
5. **Security audit** — input handling, syscall usage, buffer sizes, pointer validation. File findings in `docs/audit/YYYY-MM-DD-audit.md`
6. **Additional tests / benchmarks** from findings
7. **Post-review benchmarks** — prove the wins against step 2
8. **Documentation audit** — ADRs for decisions, source citations (HSV→RGB algorithm), guides for the public CLI surface
9. **Repeat if heavy** — keep drilling until clean

### Work Loop (continuous)

1. **Work phase** — features, roadmap items, bug fixes
2. **Build check** — `cyrius build`
3. **Test + benchmark additions** for new code
4. **Internal review** — performance, memory, correctness, edge cases
5. **Security check** — any new syscall usage, user input handling, buffer allocation
6. **Documentation** — update CHANGELOG, roadmap, `docs/development/state.md`, any ADR the change earned
7. **Version check** — `VERSION`, `cyrius.cyml`, CHANGELOG header in sync
8. **Return to step 1**

### Security Hardening (before every release)

Every project runs a security audit pass before release — see [first-party-standards § Security Hardening](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/first-party-standards.md#security-hardening-required-before-every-release) for the full list. anuenue-specific minimum:

1. **Input validation** — argv flags validated; stdin bytes treated as untrusted
2. **Buffer safety** — every `var buf[N]` verified; N is **bytes**; line-buffer is bounded
3. **Syscall review** — no surprise syscalls. Measured, not read: `scripts/fault-check.sh` records every syscall of each route under gdb and fails on anything outside its allowlist. Adding a syscall is a decision: update the allowlist and ADR 0001's table together
4. **No command injection** — anuenue never `exec()`s anything; verify this stays true
5. **UTF-8 robustness** — invalid byte sequences must not panic, must not over-read

### Closeout Pass (before every minor/major bump)

Run a closeout pass before tagging `X.Y.0` or `X.0.0`. Ship as the last patch of the current minor.

1. **Full test suite** — `cyrius test` passes, zero failures
2. **Benchmark baseline** — `cyrius bench`, save CSV; compare against prior closeout
3. **Dead code audit** — remove unused functions; record remaining floor in CHANGELOG
4. **Refactor pass** — consolidate the minor's additions
5. **Code review pass** — walk diffs end-to-end for missed guards, off-by-ones, silently-ignored errors
6. **Cleanup sweep** — stale comments, dead branches, unused includes, orphaned files
7. **Security re-scan** — quick grep for new `sys_system`, unchecked writes, unsanitized input
8. **Downstream check** — listed consumers in `state.md` still build green against the new version
9. **Doc sync** — CHANGELOG, roadmap, `docs/development/state.md`, CLAUDE.md (if durable content changed)
10. **Version verify** — `VERSION`, `cyrius.cyml`, CHANGELOG header, intended git tag all match
11. **Full build from clean** — `rm -rf build && cyrius deps && CYRIUS_DCE=1 cyrius build` passes

### Task Sizing

- **Low/Medium effort**: batch freely — multiple items per work loop cycle
- **Large effort**: small bites only — break into sub-tasks, verify each before moving to the next
- **If unsure**: treat it as large

### Refactoring Policy

- Refactor when the code tells you to — duplication, unclear boundaries, measured bottlenecks
- Never refactor speculatively. Wait for the third instance
- Every refactor must pass the same test + bench gates as new code
- 3 failed attempts = defer and document — don't burn time in a rabbit hole

## Cyrius Conventions

- All struct fields are 8 bytes (`i64`), accessed via `load64` / `store64` with offset
- Heap allocation via `fl_alloc()` / `fl_free()` (freelist) for data with individual lifetimes
- Bump allocation via `alloc()` for long-lived data
- Enum values for constants
- Heap-allocate large buffers — a `var buf[256000]`, in a function too, is static memory for the whole run. From cyrius 6.7.20 it adds nothing to the file; before, it added its full size
- House forms, once needed by the compiler and kept for one consistent style: flag + `continue` rather than `break` in a loop that declares `var`s, `(0 - N)` for a negative constant, nested `if` blocks rather than mixed `&&` / `||`, `return 0;` rather than a bare `return;`. All four plain forms compile and run correctly on 6.7.24 (probed at v1.5.3)
- `match`, `trait`, `const`, `true`, `false`, `do` and `dyn` are reserved — don't use them as names
- `var` is block-scoped: two sibling blocks may each declare `var x`; twice in one block is a `duplicate variable` compile error
- **A bare `var a[N]` in a fn is N bytes: an array of k pointers is `var a[8 * k]`.** An overrun corrupts a neighbouring local silently, and can surface far away. At v1.4.3, appending one test group to `tests/anuenue.tcyr`'s `main()` crashed the suite in an unrelated early group. It was filed as a cyrius miscompile. cyrius 6.7.14 traced it to anuenue's own `var argv2[8]` holding two pointers: the second `store64` overwrote the next local's stack slot. That only mattered once `main()` passed 256 local slots and the register allocator stopped keeping the local in a register. Fixed at v1.5.1. `cyrius lint` names this shape from 6.7.11, and `scripts/lint-check.sh` runs it over `src/`, `tests/` and `fuzz/` — keep that gate at zero warnings.
- **Put each new unit-test group in its own function.** The per-cut test functions (v1.4.4's split of `main()`) stay. A crash then names a small function, not a 250-local one.
- **Do not rely on implicit literal→`Str` coercion across a function boundary.** The conversion allocates, so with no heap the callee gets 0 and the text is gone; and a literal *returned* from a function declared `: Str` is still not converted on 6.7.24 (through 6.6.4 neither was one in `return f(K, "lit")`). Convert explicitly with `str_new(cstr, strlen(cstr))` at the boundary and check the result — see [ADR 0004](docs/adr/0004-stderr-only-observability.md)

## Dependencies (durable map; versions in state.md)

| Dep | Role | Notes |
|-----|------|-------|
| `darshana` | ANSI color escape generation (24-bit / 256 / 16-color fallback paths) | Substrate. anuenue should NEVER emit raw `\x1b[...m` — always via darshana. |
| `cmdit` | CLI / argument parsing (getopt-long; the stdlib `flags` parser productized) | Adopted at v1.1.4. Its error taxonomy is append-only: when a bump adds a code anuenue's flag set can reach, `src/main.cyr`'s parse-error switch names it and `fuzz/flag-parser.fcyr`'s set check grows with it. |
| `sakshi` | Errors / tracing / structured logging | Canonical per first-party-standards. No inline error types. Wired at v1.2.1 via `src/observe.cyr`. A **stdlib module** from v1.4.1 (in `[deps].stdlib`, no `[deps.sakshi]` git pin): its version is whatever the pinned toolchain's snapshot ships, so a `cyrius` bump is a sakshi bump. **stderr only** — never `sakshi_output_file` / `_udp`, which would breach the capability bound. See [ADR 0004](docs/adr/0004-stderr-only-observability.md). |
| `agnostik` | Shared Result / Error type shapes | Used wherever sakshi APIs surface. Every anuenue failure path returns through `anuenue_fail(kind, msg)`; kind → exit code is `STIK_ERR_INVALID_ARGUMENT` → 2, everything else → 1. |
| Cyrius stdlib | string, fmt, alloc, io, vec, str, syscalls, assert, bench, args, chrono, sakshi | Auto-resolved by `cyrius deps`. `args` added at M2 (`flags` too, dropped for cmdit at v1.1.4); `chrono` at M4 for `sleep_ms` + `clock_now_ns`; `sakshi` at v1.4.1. |

HSV→RGB math is inline in `src/hsv.cyr` (~30 lines incl. phase-wrap + 6-sector branch table; no `abaco` dep needed). See [ADR 0002](docs/adr/0002-hsv-inline-not-abaco.md) for the design + post-v1.0 revisit triggers.

## CI / Release

- **Toolchain pin**: `cyrius = "X.Y.Z"` field in `cyrius.cyml [package]`. CI and release both read this; no hardcoded version strings in YAML.
- **Dead code elimination**: every `cyrius build` in CI and release runs with `CYRIUS_DCE=1` — it is the documented build mode, and CI and the release artifact must be built identically. On cyrius 6.5.x it only NOPed unreachable functions in place (no size change); from 6.6.x the x86_64 build compacts them out again, and from 6.7.21 it drops the string literals only they used, so it changes the size substantially. Measured figures live in `state.md` § Binary.
- **Binary size is tracked, never capped.** Record it every release in `state.md` and attribute any step change (toolchain? dep? our code?). The 512 KB cap was removed at v1.2.2: the number now measures the first-party dep surface far more than it measures anuenue, and capping the total would mean vetoing darshana / sakshi / agnostik / cmdit's right to grow from downstream. A jump is a fact to explain, not a threshold to fail.
- **Tag filter**: release workflow triggers on `tags: ['[0-9]*']` — semver-only.
- **Version-verify gate**: release asserts `VERSION == cyrius.cyml version == git tag` before building.
- **Workflow layout**:
  - `.github/workflows/ci.yml` — install (upstream `install.sh`), verify-layout, deps, DCE build, lint, test, golden-check, animate-smoke, fuzz, allocfail-check, pty-check, signal-check, fault-check (installs gdb), robustness-check, observe-check, agnos-check (the build; its run needs mirshi), distlib-drift, version-consistency
  - `.github/workflows/release.yml` — version gate → CI gate → DCE build → artifacts

## Docs

- [`docs/adr/`](docs/adr/) — architecture decision records (*why X over Y?*)
- [`docs/architecture/`](docs/architecture/) — non-obvious constraints (*what's true about the code?*)
- [`docs/guides/`](docs/guides/) — task-oriented how-tos
- [`docs/examples/`](docs/examples/) — runnable examples
- [`docs/development/roadmap.md`](docs/development/roadmap.md) — milestones through v1.0
- [`docs/development/state.md`](docs/development/state.md) — live state snapshot
- [`CHANGELOG.md`](CHANGELOG.md) — source of truth for all changes

Full doc-tree convention: [first-party-documentation.md](https://github.com/MacCracken/agnosticos/blob/main/docs/development/planning/first-party-documentation.md).

## CHANGELOG Format

Follow [Keep a Changelog](https://keepachangelog.com/). Performance claims **must** include benchmark numbers. Breaking changes get a **Breaking** section with migration guide. Security fixes get a **Security** section with CVE references where applicable.
