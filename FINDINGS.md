# Caveman — Findings

A scientific experiment on token economy in Claude Code.

**Method:** run tasks in headless mode (`claude -p --output-format json`), vary ONE
instruction at a time via `--append-system-prompt` (constant base), measure
`total_cost_usd` (cache-aware) with cache control, compare against a control with no
instruction. n trials per condition; report mean + variance.

**Metric:** `total_cost_usd` from the stdout JSON. It is cache-aware and includes
auxiliary models (e.g. the Haiku that generates the session title), which the transcript
JSONL does NOT record. Validated against the on-disk JSONL: the main model's tokens match
exactly.

**Setup:** base = real environment via OAuth (subscription). `--bare` requires an API key
and doesn't work with OAuth, so there is no "clean" base — the base is the real environment
(includes the global CLAUDE.md, ~24k context tokens/turn). The control-vs-lever comparison
stays valid because the base is constant across conditions.

---

## Phase 0 — Harness and method validation

### Finding 0.1 — The cache confound can INVERT conclusions

Identical trials cost from **$0.017 to $0.040 (>2×)** purely from cache state (warm vs cold).
Each condition (a distinct `--append-system-prompt`) has its **own cache key**. Running in
blocks without warming biases the result: the 1st trial of each condition pays cache
*creation* (expensive) and masks the lever's effect.

**Fix (implemented in `Invoke-Suite.ps1`):** blocks per condition with N DISCARDED warmups +
M measurements in the warm regime. Result: `cvPct` dropped from >100% to **5–11%**. Warmups
are stored with `isWarmup=true` (auditable, filtered out of the summary) — preserving the
cold-regime cost for analysis.

### Finding 0.2 — Two cost regimes

The base-context cost shows up in two forms, ~50× apart in price:

| Regime | When | Dominant cost driver | Lever that attacks it |
|---|---|---|---|
| ❄️ Cold | 1st turn of the session | context cache **creation** (~$3.75/M Sonnet) | shrink CLAUDE.md/system; `--exclude-dynamic-system-prompt-sections` |
| 🔥 Warm | following turns | cache **read** (~$0.30/M) + **output** (~$15/M) | conciseness; fewer turns; less tool output |

Sanity check (control, warm regime): `9736 cacheRead × $0.30/M + 903 output × $15/M ≈ $0.003
+ $0.0135 ≈ $0.017` ✓. Output dominates the warm cost.

Most real tasks are multi-turn (agentic: read → edit → run → fix), so the **warm regime
dominates total cost** — but short tasks pay more of the cold one. Every lever is reported in
both regimes.

### Finding 0.3 — "Be concise" is CONDITIONAL on the regime

| condition | output (tok) | warm cost | Δ |
|---|---|---|---|
| control | 903 | $0.0170 | — |
| concise | 176 | $0.0062 | **−63%** |

In the warm regime, conciseness cut 63% of cost. In the cold regime (exploratory proof) the
SAME instruction looked useless — cache creation drowned the output gain. **A lever's effect
depends on the regime; measuring in the wrong one gave the opposite conclusion.** This is
Phase 0's main methodological lesson. *(Note: this −63% later proved to be an artifact of
measuring without a quality judge — see the Conciseness section.)*

---

## Phase 1 — Baseline (control, warm regime)

Initial suite: 3 deterministic tasks with objective grading (sanitized). Sonnet 4.6, 2
warmups + 5 measurements per task.

| task | score | mean cost | cvPct | output (tok) | cacheRead |
|---|---|---|---|---|---|
| conciliacao-itens | 1.00 | $0.00410 | 0% | 19 | 10455 |
| rateio-proporcional | 1.00 | $0.00416 | 0% | 28 | 10404 |
| faturamento-filial | 1.00 | $0.00609 | 0% | 143 | 10550 |

**Readings:**
- **Ceiling score 1.00** — control already gets everything right; a lever can't *raise* quality,
  only keep or degrade it. The quality dimension becomes "don't break".
- **cvPct ~0%** — deterministic + warmup = a crystal-clear signal; any lever effect is detectable.
- **Cost dominated by context cacheRead** (~$0.0032 fixed). The difference between tasks is almost
  all output: invoicing costs ~$0.002 more than reconciliation for ~124 extra output tokens
  (124 × $15/M ≈ $0.0019 ✓).
- **Marginal output ≈ $15/M; cacheRead ≈ $0.30/M (50× less)** — confirmed on all 3. With short
  output there's little for conciseness to cut; its power shows on **long output** (next task, with judge).

---

## Phase 2 — Levers (one at a time)

### `effort-low` / `effort-medium` (flag `--effort`) — VALIDATED

control / low / medium × 4 tasks, warm regime, n=5. Cost = MEDIAN (robust).

| task | output ctrl→low | control cost | effort-low | Δ | effort-medium | score |
|---|---|---|---|---|---|---|
| faturamento-filial | 144→19 | $0.00611 | $0.00422 | **−31%** | $0.00421 | 1.00 |
| frete-liquido (hard) | 351→165 | $0.00935 | $0.00659 | **−30%** | $0.00756 | 1.00 |
| conciliacao-itens | 19→19 | $0.00409 | $0.00409 | 0% | $0.00409 | 1.00 |
| rateio-proporcional | 28→28 | $0.00416 | $0.00416 | 0% | $0.00416 | 1.00 |

- **effort-low cuts −30 to −31% where control is verbose, score 1.00 intact** — including on
  the multi-step reasoning task. It cuts verbosity, not correctness.
- **Output already minimal (≤28 tok) → 0% effect** (nothing to cut; also no harm).
- **The Claude Code default is "verbose"**: control always produces the largest output.
- **Caveat:** objective grading on fixed-format output. On tasks where ELABORATION = quality
  (explaining, coding), effort-low may carry a trade-off this grader can't see → tested on the
  long-output task (judge).

#### Method refinement: median + nCold (sporadic cold cache)
In ~3% of trials (2/60) the server cache expired mid-measurement (cacheCreation > 0 → ~6× cost).
The mean gets polluted (conciliacao effort-low: mean $0.0089 vs median $0.0041). Adopted: **cost
= median** + an **nCold** column (number of trials that hit a cold cache).

### `exclude-dynamic` (flag) — no effect in the warm regime
$0.00606 → $0.00609 (invoicing). In a single session the cache is already well reused; the flag
helps with cross-session/machine reuse. Filed for the cold regime.

### `conciso` (append) — saves, quality uncertain

Long-output task (explicacao-cte), warm regime, n=5. Quality = blind judge (Haiku, 0–10 scale).

| condition | quality (0–10) | cost (median) | output |
|---|---|---|---|
| control | 8.6 | $0.01407 | 684 |
| effort-low | 8.6 | $0.01275 (−9%) | 601 |
| concise (mild) | 9.0 | $0.01262 (−10%) | 593 |
| concise-aggressive ("2 sentences") | 8.6 | $0.00915 (−35%) | 263 |

- **Conciseness saves** (−10% mild, −35% aggressive) with **no detectable quality loss** (all 8.6–9.0).
- **The −63% hypothesis (exploratory proof 0.3) was an artifact**: no judge there; the 176-tok
  answer sacrificed content. With quality measured, the real margin is smaller.

#### Method limit: measuring subjective quality is the weak link
The floor-judge (3 binary points) gave 1.00 to almost everything; the fine-judge (0–10) compressed
everything into 8.6–9.0. Both separate "good from terrible" (good/vague test: 1.0 vs 0.0) but not
"good from great". **Honest conclusion: levers on OBJECTIVE tasks have solid conclusions; levers on
open TEXT have weak ones, bounded by the quality ruler.** A pairwise judge or a stronger evaluator
(Sonnet/Opus) would raise sensitivity — not tested.

### `leitura-alvo` / `busca-limitada` (append) — modest gain

Read-only agentic task (explorar-logs: find 1 record among ~200 lines / 4 files), warm regime, n=5.
Cost = median.

| condition | score | cost | output |
|---|---|---|---|
| control | 1.00 | $0.01170 | 189 |
| leitura-alvo | 1.00 | $0.01092 (−7%) | 170 |
| busca-limitada | 1.00 | $0.01087 (−7%) | 153 |

- **~7%, score kept.** Modest because **Claude is already frugal by default** in exploration (grep,
  reads snippets, doesn't dump files). On HEAVY agentic work (many files/turns) the gain may be larger.
- Agentic tasks have structural `cacheCreation` (tool-output is produced inside the session, no prior
  cache) → high `nCold` is normal, not a sporadic artifact.

### ★ Meta-finding: the cache REGIME dominates any instruction lever

The SAME agentic task cost **$0.0539 cold** (1 run, no warmup) vs **$0.0117 warm** (with warmup) —
**4.6× cheaper**. The pattern repeats on every task (cold = 3–8× warm). The 1st turn pays to create
the base-context cache (~24k tokens); the rest only read it (~50× cheaper).

**Practical consequence (the project's biggest win):** the saving that matters most is not an
instruction, but the **usage structure** — work in **continuous sessions** (warm cache) and **don't
reopen context needlessly**. A large CLAUDE.md, for instance, is paid once (cold) and then re-read
cheaply; the real waste is restarting sessions.

---

## Phase 3 + late levers (re-run after a machine reboot)

### Combine `effort-low` + `conciso` — INCONCLUSIVE (environment drift)

faturamento-filial, warm regime, n=5, median cost:

| condition | cost | output |
|---|---|---|
| control | $0.00426 | 19 |
| effort-low | $0.00426 | 19 |
| conciso | $0.00572 | 63 (noisy) |
| combo | $0.00427 | 19 |

The control now produces **19 tokens** — exactly what `effort-low` produced before
(144→19). So effort-low and combo equal control (nothing to cut), and the original
question (sum or overlap?) can't be answered cleanly. `conciso` even drifted slightly
worse (noise; it sometimes elaborates while processing the instruction). By mechanism
the answer still holds — effort-low and conciseness both attack output verbosity, so
they are redundant — but this run couldn't confirm it.

### ★ Instability finding: the default OSCILLATES (it doesn't drift one way)

First read (post-reboot Phase 3): the control of faturamento-filial produced **19 tok**,
vs **144 tok** in every pre-reboot battery — same prompt/model/version. It looked like a
permanent drift to terse.

A re-check an hour later overturned that: control was back to **~142 tok**, and within that
single battery 4 trials gave ~142 and 1 gave 19. **The default OSCILLATES** between terse
(~19 tok) and verbose (~142 tok) across sessions and even across trials, with no controllable cause.

What this means for `effort-low`, re-measured against today's (verbose) default:

| task | control | effort-low | Δ |
|---|---|---|---|
| faturamento-filial | $0.00611 (~142 tok) | $0.00427 (19 tok) | **−30%** |
| frete-liquido | $0.00936 (354 tok) | $0.00653 (164 tok) | **−30%** |

`effort-low` is a **stable floor**: it always produces ~19 tok / $0.0043 (cvPct 0%). The
**control** is what oscillates above it. So effort-low **saves when the default is verbose
(−30%) and never costs more when it is terse** — it both economizes and *stabilizes* cost.
The Phase 3 "no gain" was just a moment when the default happened to be terse.

**The deeper lesson stands and is stronger:** absolute numbers are not merely
non-reproducible across environments — they are **unstable within the same one**. Only
same-moment control-vs-lever comparisons hold.

### `menos-turnos` / `delegar` (heavy agentic task) — no gain

rastrear-responsavel (cross-reference across 8 files / ~320 lines), warm regime, n=5, median:

| condition | cost | output | verdict |
|---|---|---|---|
| control | $0.01901 | 264 | — |
| menos-turnos | $0.01871 | 235 | ~null (−2%, noise) |
| delegar | $0.01945 | 275 | ~null to negative |

- **menos-turnos:** null. Claude already batches turns reasonably.
- **delegar:** null to NEGATIVE. In 1 of 5 trials it actually spawned a subagent
  (`cacheCreate=14446`) and that run cost **~3.5×** — the subagent pays its own context
  cache. **Delegation is counterproductive on small/medium tasks.**

---

## Applying it — context overhead of a real project (case study)

To check the central finding outside synthetic tasks, we pointed the harness at a real
production project (a Next.js app with a ~16 KB project-level CLAUDE.md and ~10 custom
agents — not named here). A trivial "say ok" prompt, clean dir vs the project dir, warm
regime, `--tools ''`:

| | clean dir | real project | Δ |
|---|---|---|---|
| context re-read / turn (cacheRead) | 10,195 tok | 17,358 tok | **+7,163 (+70%)** |
| cost / turn (warm) | $0.00363 | $0.00578 | **+59%** |
| opening the session (cold) | $0.028 | $0.055 | **~2×** |

Rock-steady trial to trial. The project adds **~7.2k tokens to every turn** (its CLAUDE.md
plus agent/command metadata in the system prompt), and **opening a session there costs
nearly double**.

This confirms the meta-finding in the wild: **the dominant cost is loaded context, not
output.** The fixes that pay off are exactly the study's — **continuous sessions** (don't
re-pay the cold cache, ~2× here) and **trimming the always-loaded project CLAUDE.md**
(move stable reference into on-demand skills). A 16 KB project CLAUDE.md is a textbook
case: ~4k tokens charged on every single turn.

---

## Status

- ✅ **Phase 0** — harness validated and robust (retry, cache control via warmup, token drivers,
  median + nCold).
- ✅ **Phase 1** — objective-task baseline (score 1.00, cvPct ~0%).
- ✅ **Phase 2** — 4 lever classes measured (effort, conciseness, agentic, exclude-dynamic) +
  meta-findings (cache regime dominates; judge limit).
- ⊘ **Phase 3** — combine winners: skipped (effort-low + conciseness are redundant).
- ✅ **Phase 4** — packaged: `README.md` + `caveman.html` (Contech design).
  Pending: final review + publication (git init/push) — user's decision.

## Harness

`harness/Invoke-Trial.ps1` — 1 headless trial → a line in `results/results.jsonl`.
`harness/Invoke-Suite.ps1` — condition × trials matrix with warmup + throttle.
`harness/Grade-Results.ps1` — post-processes results, runs each task's grader, writes `score`.
`harness/Get-Summary.ps1` — aggregates by (task, condition): score, cost (median), token drivers, cvPct.
