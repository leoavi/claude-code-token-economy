# Caveman — Logbook

A chronological record of the journey (the "how I got here"), complementing `FINDINGS.md`
(the "what I found"). This logbook + the findings become the README and the explanatory HTML.

## 2026-06-02 — Conception and Phase 0

**Starting question:** how to save tokens in Claude Code, scientifically validated, and
package it as a reusable instruction + a public community repo?

**Starting decisions:**
- Metric = USD cost (cache-aware), not raw count — because a cache hit costs ~10% of normal
  input; optimizing count without looking at cache leads to the wrong conclusion.
- Workload = real Contrans mix, sanitized for the repo.
- Base = real environment via OAuth (we tested `--bare`; doesn't work without an API key).

**Building the harness (headless):**
- `claude -p --output-format json` delivers `total_cost_usd` + `usage` + `modelUsage`.
  Validated against the on-disk transcript JSONL: tokens match. Discovery: the JSONL doesn't
  record auxiliary models (title Haiku), so the stdout JSON is the cost source of truth.
- Confirmed the real flags in `--help` (the Claude guide hallucinated `--max-turns`,
  `--append-system-prompt-file`). Useful finds: `--effort`, `--json-schema`,
  `--exclude-dynamic-system-prompt-sections`.

**The turn (cache confound):**
- 1st run (no cache control) suggested "be concise" doesn't save — control and concise tied
  on cost despite 5× less output.
- The variance was huge (>2× between identical trials). Cause: cache state (warm/cold) dominated
  cost, and each `--append-system-prompt` has its own cache key.
- Redesigned (`Invoke-Suite.ps1`): blocks per condition with discarded warmups + warm-regime
  measurement. cvPct dropped from >100% to 5–11%.
- With cache controlled, the result INVERTED: conciseness cuts 63% of cost in the warm regime.
  The 1st conclusion was wrong because it measured in the wrong cache regime. Hence the two-regime
  framework (FINDINGS 0.2).

**Lesson that becomes a repo chapter:** measuring token economy without controlling the cache
can invert the conclusion.

## 2026-06-02 — Phase 1: suite + baseline

- Documentation set as a cross-cutting requirement (growing JOURNAL + FINDINGS).
- Grading design: objective where verifiable; blind judge for open text; golden rule = a lever
  only wins if it cuts cost without lowering the score.
- Tasks are synthetic (sanitized) analogs. First: `faturamento-filial` (objective grading).
- Suite expanded to 3 objective tasks (+ conciliacao-itens, rateio-proporcional). Grading infra
  (`Grade-Results.ps1` + meanScore in `Get-Summary`) validated with fake data, no API spent.
- **Baseline closed** (control, warm regime, Sonnet): score 1.00 on all three, cvPct ~0%. Cost
  dominated by context cacheRead; marginal output ~$15/M confirmed. Conciseness levers need a
  long-output task to shine.
- Lever catalog built (`LEVERS.md`), classified by regime.

## 2026-06-02 — Phase 2: effort lever

- Harness extended for per-condition flags. Battery control/low/medium × 4 tasks (n=5):
  **effort-low validated** — −30 to −31% where control is verbose, score 1.00 even on the hard
  task (frete-liquido). The Claude Code default is verbose.
- Sporadic cold cache (~3% of trials) inflated the mean → adopted median + nCold.
- exclude-dynamic: no effect in the warm regime.

## 2026-06-02 — Phase 2: judge + conciseness (long output)

- Blind judge built (Haiku via `--json-schema` → verdict in `structured_output`, not `result`).
  Task `explicacao-cte` (long open output).
- Battery control/effort-low/concise/concise-aggressive: all cut cost (−9 to −35%) with no
  DETECTABLE quality loss. effort-low had no trade-off on elaboration.
- **Limit found:** the judge (binary floor and 0–10 scale) has low discriminating power across
  reasonable answers → conclusions about subjective quality are weak. Objective grading (math
  tasks) is the solid ground.

## 2026-06-02 — Phase 2: agentic levers + the regime meta-finding

- Read-only agentic task (`explorar-logs`) + harness extended (`-WorkDir`). Battery
  control/leitura-alvo/busca-limitada: **~7%, score 1.00**. Claude is already frugal in
  exploration; the lever only helps at the margin.
- **★ Meta-finding:** the SAME task cost $0.0539 (cold) vs $0.0117 (warm) = 4.6×. The cache
  regime dominates any instruction lever. Biggest saving = continuous sessions (warm cache), not
  reopening context.
- Phase 2 essentially covered.

## 2026-06-02 — Phase 4: packaging

- Phase 3 (combine winners) skipped — effort-low + conciseness are redundant (both cut verbosity).
- Generated `README.md` and `caveman.html` (Contech design system). Translated docs to English
  for the public repo; task prompts and PowerShell comments kept in pt-BR (experiment data + code).
- Git init + initial commit. Published: https://github.com/leoavi/claude-code-token-economy (public).

## 2026-06-02 — Workflow pass + late levers (post-reboot)

- Translation review run as a **5-agent workflow** (one native editor per file): 12 surgical
  fixes, all docs rated excellent. Committed + pushed.
- Ran the remaining experiments via the harness (measurement must stay sequential/cache-controlled,
  so a parallel workflow would violate the methodology). A machine reboot killed the first run;
  re-ran clean.
- **Phase 3 (combine effort-low + conciso): inconclusive** — the default went terse between
  sessions (see drift), so there was no verbosity left to cut.
- **`menos-turnos` / `delegar`: no gain** on a heavy cross-reference task; `delegar` is
  counterproductive (the subagent pays its own context cache, ~3.5× that run).
- **★ Oscillation (corrected):** the default doesn't drift one way — it OSCILLATES. control of
  faturamento read 19 tok in Phase 3, then ~142 again an hour later (even varying trial-to-trial).
  A re-check confirmed `effort-low` still cuts −30% against a verbose default (faturamento + frete)
  and is a stable floor (~19 tok, cvPct 0%). Absolute numbers are unstable even within one
  environment; only same-moment comparisons hold.
- Added `INSTRUCTION.md` (distilled, paste-ready) + MIT `LICENSE`.

## 2026-06-02 — Applied to a real project (case study)

- Pointed the harness at a real production project (anonymized — not named): measured its
  context overhead vs a clean dir. The project adds **~7.2k tokens/turn** (its 16 KB project
  CLAUDE.md + ~10 custom agents) and **~2× cold cost** to open a session (+70% cacheRead,
  +59% $/turn). Confirms the meta-finding in the wild. Documented (anonymized) in FINDINGS.
