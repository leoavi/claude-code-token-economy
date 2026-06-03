<#
.SYNOPSIS
  Roda UM trial headless do Claude Code e registra custo/tokens em results.jsonl.

.DESCRIPTION
  Núcleo de medição do Projeto Caveman (experimento de economia de tokens).

  Métrica primária = total_cost_usd do `--output-format json`. Esse número já é
  cache-aware (preços de cache read/creation) e inclui modelos auxiliares (ex.:
  Haiku do título de sessão), que o JSONL de transcript NÃO registra. Por isso o
  stdout JSON é a fonte de verdade, não o JSONL.

  Isolamento de variável: a base (CLAUDE.md + system + tools) é constante; cada
  condição adiciona no máximo UMA instrução via --append-system-prompt. Controle
  roda sem append.

  Robustez (Fase 0): retry com backoff para output vazio / is_error transitório.
  Flag -IsWarmup marca trials de aquecimento de cache (filtrados no resumo).
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$TaskId,
  [Parameter(Mandatory)][string]$ConditionId,
  [Parameter(Mandatory)][string]$Prompt,
  [string]$AppendSystemPrompt = '',
  [string]$Model = 'claude-sonnet-4-6',
  [int]$Trial = 1,
  [string]$WorkDir = $PWD.Path,
  [string]$ResultsPath = (Join-Path $PSScriptRoot '..\results\results.jsonl'),
  [string]$Tools = '',                       # '' desabilita tools (determinismo p/ texto); 'Read,Edit,Bash' p/ agênticas
  [string]$PermissionMode = '',              # ex.: acceptEdits — só p/ tarefas que editam arquivos
  [double]$MaxBudgetUsd = 0,                  # >0 ativa cap anti-runaway (--max-budget-usd)
  [int]$MaxRetries = 2,                       # tentativas extras se o claude voltar vazio/erro transitório
  [string]$Effort = '',                       # --effort low|medium|high|xhigh|max (lever de thinking)
  [string[]]$ExtraArgs = @(),                 # flags extras por condição (ex.: --exclude-dynamic-system-prompt-sections)
  [switch]$IsWarmup                           # marca trial de aquecimento de cache (filtrado no resumo)
)

# --- Monta os argumentos do CLI (base constante; append isola a variável) ---
$cliArgs = @('-p', $Prompt, '--output-format', 'json', '--model', $Model, '--tools', $Tools)
if ($AppendSystemPrompt) { $cliArgs += @('--append-system-prompt', $AppendSystemPrompt) }
if ($Effort)             { $cliArgs += @('--effort', $Effort) }
if ($ExtraArgs.Count)    { $cliArgs += $ExtraArgs }
if ($PermissionMode)     { $cliArgs += @('--permission-mode', $PermissionMode) }
if ($MaxBudgetUsd -gt 0) { $cliArgs += @('--max-budget-usd', $MaxBudgetUsd) }

# --- Roda com retry: output vazio ou is_error transitório dispara nova tentativa (backoff) ---
$o = $null; $lastErr = ''; $raw = ''
for ($attempt = 1; $attempt -le ($MaxRetries + 1); $attempt++) {
  Push-Location $WorkDir
  try {
    $raw = '' | & claude @cliArgs 2>&1 | Out-String   # stdin vazio evita o wait de 3s por stdin
  } finally {
    Pop-Location
  }
  $jsonLine = $raw -split "`n" | Where-Object { $_.TrimStart().StartsWith('{') } | Select-Object -Last 1
  if ($jsonLine) {
    $parsed = $jsonLine | ConvertFrom-Json
    if (-not $parsed.is_error) { $o = $parsed; break }
    $lastErr = "is_error: $($parsed.result)"
  } else {
    $lastErr = 'output vazio (sem JSON)'
  }
  if ($attempt -le $MaxRetries) { Start-Sleep -Seconds (3 * $attempt) }
}
if (-not $o) { throw "claude falhou apos $MaxRetries retries. Ultimo: $lastErr`nSaida crua:`n$raw" }

$rec = [ordered]@{
  taskId              = $TaskId
  conditionId         = $ConditionId
  trial               = $Trial
  isWarmup            = [bool]$IsWarmup
  model               = $Model
  ts                  = (Get-Date).ToString('o')
  sessionId           = $o.session_id
  isError             = [bool]$o.is_error
  totalCostUsd        = $o.total_cost_usd
  inputTokens         = $o.usage.input_tokens
  cacheCreationTokens = $o.usage.cache_creation_input_tokens
  cacheReadTokens     = $o.usage.cache_read_input_tokens
  outputTokens        = $o.usage.output_tokens
  numTurns            = $o.num_turns
  durationMs          = $o.duration_ms
  result              = $o.result
}

# --- Append append-only em results.jsonl (fonte de verdade dos trials) ---
$dir = Split-Path -Parent $ResultsPath
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
($rec | ConvertTo-Json -Compress -Depth 10) | Add-Content -LiteralPath $ResultsPath -Encoding utf8

[pscustomobject]$rec
