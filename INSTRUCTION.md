# The instruction (distilled)

The whole point of this study was to produce a token-economy instruction worth pasting
into a `CLAUDE.md`. Here it is — and the honest version is **short**, because the study
found that most prompt levers barely move the needle.

> Copy what's useful into your own `CLAUDE.md` (translate as needed). Keep it short: an
> economy instruction that bloats your context is itself part of the problem.

---

## What actually saves cost

- **Work in continuous sessions.** The first turn of a session pays to build the context
  cache (3–8× a later turn); the rest just read it cheaply. This dwarfs every prompt-level
  lever. Don't reopen context you don't need to.
- **`--effort low` (or `/config`) for mechanical, deterministic tasks** — lookups,
  fixed-format extraction, simple math. It's a **stable floor**: the default verbosity
  oscillates (~19–142 output tokens) while `effort-low` holds steady at the low end, so it
  saves ~30% when the default is verbose and never costs more when it's terse. Raise effort
  only when the task genuinely needs reasoning or elaboration.

## What barely helps — don't bother

- **Conciseness instructions:** ~10% on long output, and quality is hard to confirm.
- **"Read only snippets / search narrowly":** ~7% — the agent is already frugal.
- **"Minimize turns":** null.
- **Delegating broad searches to a subagent:** counterproductive on small/medium tasks —
  the subagent pays its own context cache (~3.5× that run).

## The meta-rule

Measure in **your** current session before trusting any percentage. Absolute numbers drift;
only same-moment comparisons hold. The harness in this repo re-checks any of these in minutes.
