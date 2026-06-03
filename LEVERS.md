# Caveman — Lever Catalog

Candidate instructions/flags to save cost, classified by the regime they attack (see
`FINDINGS.md` 0.2). Each lever becomes a condition tested against control in Phase 2 —
**it wins if it cuts cost WITHOUT lowering the score**.

Mechanism:
- **append** — injected via `--append-system-prompt` (behavioral instruction).
- **flag** — a CLI flag (requires the harness to accept per-condition flags).

## 🔥 Warm regime — cheap cache-read + expensive output dominate turns 2+

| id | mechanism | hypothesis / result | status |
|---|---|---|---|
| `conciso` | append | −10% (mild) to −35% (aggressive) on long output; no detectable quality loss (but the judge discriminates weakly) | ◑ saves, quality uncertain |
| `nao-ecoar` | append | "don't repeat data/files already in context" cuts output | to test |
| `leitura-alvo` | append | ~7% in exploration; default already frugal | ◑ modest gain |
| `busca-limitada` | append | ~7% in exploration; default already frugal | ◑ modest gain |
| `menos-turnos` | append | ~null (−2%, noise) on a heavy multi-file task; Claude already batches turns | ⬜ no gain |
| `delegar-subagente` | append | counterproductive: when it delegates, the subagent pays its own context cache (~3.5× that run) | ⬜ counterproductive (small/medium tasks) |

## ❄️ Cold regime — base-context cache-creation dominates turn 1

| id | mechanism | hypothesis / result | status |
|---|---|---|---|
| `exclude-dynamic` | flag `--exclude-dynamic-system-prompt-sections` | improves cross-session cache reuse | ⬜ no effect in warm regime |
| `claude-md-enxuto` | (base) | shrinking the global CLAUDE.md cuts cache-creation | NOT testable via append (needs `--bare`/API key); measure observationally |

## ⚙️ Effort — affects thinking tokens; can touch both regimes

| id | mechanism | hypothesis / result | status |
|---|---|---|---|
| `effort-low` | flag `--effort low` | −30 to −31% where control is verbose; 0% if output is already minimal; score 1.00 even on a hard task | ✅ VALIDATED (objective grading) |
| `effort-medium` | flag `--effort medium` | intermediate (−19 to −31%); score 1.00 | ✅ validated |

## Design notes

- `append` levers are testable on any task. Those depending on tool use
  (`leitura-alvo`, `busca-limitada`, `menos-turnos`, `delegar-subagente`) need **agentic**
  tasks — they apply once an agentic task (read-only or sandboxed) exists.
- `flag` levers require extending the harness to accept per-condition flags (effort,
  exclude-dynamic).
- **One lever at a time** (isolate the variable); combine winners in Phase 3.
