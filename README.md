# 🪨 Caveman — token economy in Claude Code, via the scientific method

> *Spend tokens like a caveman: only the essential.*
>
> How much can you **actually** save in Claude Code with instructions? Instead of
> guessing, we **measured** — scientific method, controlled variables, automated
> grading. This repo is the method, the results, and the path that led to them.

> 🌐 **Language note:** docs are in English; the task prompts under `tasks/` and the
> PowerShell comments are in Portuguese — they are synthetic analogs of the author's
> real (Brazilian logistics) workload, and translating them would change the measured
> data.

---

## TL;DR — what actually saves money

Ordered by impact (measured, not guessed):

| # | Lever | Saving | How to use | Confidence |
|---|---|---|---|---|
| ★ | **Continuous session (warm cache)** | **3–8×** | Don't reopen context needlessly; work in long sessions | high |
| 1 | **`--effort low`** | **−30%** (down to −10% on tasks that elaborate) | `claude --effort low` or via `/config`, when the task needs no deep reasoning | high |
| 2 | **Conciseness** (instruction) | −10% to −35% | "be concise, no preamble" in CLAUDE.md | medium\* |
| 3 | **Frugal read/search** | ~7% | "read only snippets, search narrowly" | medium |
| – | `--exclude-dynamic-system-prompt-sections` | ~0% | (helps cross-session reuse, not within one session) | high |

\* *lower confidence because measuring subjective quality is hard — see [meta-lessons](#meta-lessons).*

**The core lesson:** the biggest waste isn't a verbose instruction — it's **paying to
re-create the context cache** every time you reopen a session. The first turn of a
session costs 3–8× the following ones.

---

## The problem almost everyone gets wrong

Two mistakes invert any conclusion about "token economy":

1. **Token ≠ cost.** With prompt caching, input on a *cache hit* costs ~50× less than an
   output token. Cutting 700 output tokens vanishes next to the cached-context overhead.
   Measuring *token count* instead of *cost* optimizes the wrong thing.
2. **The cache regime can invert the result.** The same instruction ("be concise") looked
   **useless** measured on a cold cache and cut **63%** when measured wrong — and the real
   value, with quality controlled, is ~10%. Measure in the wrong regime, get the opposite conclusion.

→ That's why the metric is **USD cost (cache-aware)** and every lever is measured in a
**controlled warm regime** (see method).

---

## The method

- **Measurement:** Claude Code headless — `claude -p "<task>" --output-format json` →
  returns `total_cost_usd` (already cache-aware) + token breakdown. Validated against the
  on-disk transcript JSONL.
- **Isolate the variable:** constant base; each condition adds at most ONE instruction via
  `--append-system-prompt` (or a flag). Control = nothing added.
- **Cache control:** blocks per condition with *discarded warmups* + measurements in the
  warm regime. Without it, cache variance (>2×) drowns the signal.
- **Robustness:** cost = **median** (ignores sporadic cold caches); an `nCold` column counts
  the cold trials; retry with backoff; n=5 per condition.
- **Quality (the golden rule):** a lever only wins if it cuts cost **without lowering the
  score**. Objective tasks have a deterministic grader; open-text tasks use a **blind judge**
  (Haiku via `--json-schema`, unaware of which condition produced the answer).

---

## Results

### `effort` — the champion lever (objective grading, n=5)

| task | control | `effort-low` | Δ | score |
|---|---|---|---|---|
| invoicing (short output) | $0.00611 | $0.00422 | **−31%** | 1.00 |
| net-freight (reasoning) | $0.00935 | $0.00659 | **−30%** | 1.00 |
| reconciliation (minimal output) | $0.00409 | $0.00409 | 0% | 1.00 |

Cuts verbosity where the default inflates; **keeps correctness even on multi-step math**;
doesn't hurt where there's nothing to cut. The Claude Code default is "verbose".

### Conciseness — saves, quality uncertain (blind judge, long output)

| condition | quality (0–10) | cost | output |
|---|---|---|---|
| control | 8.6 | $0.01407 | 684 tok |
| concise | 9.0 | $0.01262 (−10%) | 593 tok |
| concise-aggressive | 8.6 | $0.00915 (−35%) | 263 tok |

Saves with no **detectable** quality loss — but the judge can't tell "good from great". The
famous "−63%" was an artifact of cutting content without measuring quality.

### Agentic levers — modest (Claude is already frugal)

targeted-read / limited-search cut **~7%** with score kept. Modest because **Claude is
already frugal by default** (uses grep, reads snippets, doesn't dump files). On heavy
agentic work (many files/turns) the gain may be larger (not tested here).

---

## ★ Meta-finding: the cache regime dominates

The SAME agentic task cost **$0.0539 cold** (1st call) vs **$0.0117 warm** = **4.6× cheaper**.
The pattern repeats everywhere. The saving that matters most **isn't an instruction** — it's
the usage structure: **continuous sessions, no needless context reopening**. The 1st turn pays
to create the context cache (~24k tokens); the rest only read it (~50× cheaper).

## Meta-lessons

1. **Measuring subjective quality is the weak link.** A coarse judge (binary) and a fine judge
   (0–10) both separate *good from terrible*, but not *good from great* — they compress
   everything at the top. Conclusions about **objective** tasks are solid; about **open text**, weak.
2. **Always report the regime and the median.** Sporadic cold cache and the warm/cold regime
   are the biggest confounds.

---

## Reproduce it

Requires an authenticated Claude Code and PowerShell 7+.

```powershell
# single isolated trial
.\harness\Invoke-Trial.ps1 -TaskId faturamento-filial -ConditionId control `
  -Prompt (Get-Content -Raw .\tasks\faturamento-filial\prompt.txt)

# condition × trials battery, with warmup and throttle
$conds = @(@{id='control';append=''}, @{id='effort-low';append='';effort='low'})
.\harness\Invoke-Suite.ps1 -TaskId faturamento-filial `
  -Prompt (Get-Content -Raw .\tasks\faturamento-filial\prompt.txt) `
  -Conditions $conds -Warmups 2 -Trials 5

# grade + summarize
.\harness\Grade-Results.ps1
.\harness\Get-Summary.ps1 -ResultsPath .\results\results-graded.jsonl | Format-Table -AutoSize
```

## How to apply (practical guide)

1. **Work in continuous sessions.** The biggest win is not re-paying the context cache.
2. **`--effort low`** for mechanical/deterministic tasks; raise effort only when you truly
   need reasoning or elaboration.
3. **Conciseness in CLAUDE.md** ("no preamble, straight to the point") to cut verbosity —
   calibrate: aggressive conciseness saves more but may cost clarity.
4. **Don't micro-optimize read/search** — Claude is already frugal; the gain is marginal.

→ A paste-ready version of all this lives in **[INSTRUCTION.md](INSTRUCTION.md)**.

**Real-world check:** pointing the harness at a real production project showed its
project-level CLAUDE.md + custom agents add **+70% context per turn** (and ~2× to open a
session) — see FINDINGS. The biggest lever there is exactly the study's: continuous
sessions + a leaner always-loaded context.

---

## Repo structure

```
harness/        Invoke-Trial · Invoke-Suite · Grade-Results · Get-Summary (PowerShell)
tasks/          synthetic tasks (prompt + meta + objective grader or judge)
results/        results*.jsonl — raw trial data
FINDINGS.md     findings by phase (the "what")
JOURNAL.md      chronological log (the "how I got here")
LEVERS.md       lever catalog by regime
caveman.html    single-page visual summary
INSTRUCTION.md  the distilled, paste-ready takeaways
LICENSE         MIT
```

## Scientific honesty (limitations)

- **Base = real environment** (subscription/OAuth; `--bare` won't run without an API key), so
  **absolute costs** reflect one specific setup — what **transfers is the % reduction**, not the
  dollar figure.
- **Synthetic tasks** (sanitized analogs), n=5, Sonnet 4.6. Winners deserve confirmation in your
  own environment — that's what the harness is for, reusable.
- **Subjective quality** is measured by a fallible judge (see meta-lesson 1).
- **The default oscillates.** The same control prompt swung between ~19 and ~142 output tokens
  across sessions and even across trials (no lever, same model/version). `effort-low` is a stable
  floor (~19 tok), so it saves −30% when the default is verbose and never costs more when it's terse.
  Still: re-measure in your own current session before trusting a percentage.

---

*Built with method. If you replicate it, run the harness in YOUR environment — the absolute
numbers change, the principles tend to transfer.*
