<#
.SYNOPSIS
  Roda a matriz condição × trials de UMA tarefa, com aquecimento de cache e throttle.

.DESCRIPTION
  Controla o confound de cache descoberto na Fase 0: o custo varia >2x conforme o
  cache do prompt esteja quente ou frio, e cada condição (--append-system-prompt
  distinto) tem sua própria chave de cache.

  Solução: rodar em BLOCOS por condição (cache quente e estável dentro do bloco),
  com N warmups DESCARTADOS antes das M medições. Mede o regime de custo
  permanente (cache quente) — o que representa o uso real de uma sessão contínua.
  Os warmups são gravados com isWarmup=true (auditáveis, filtrados no resumo).

  -Conditions: array de hashtables @{ id='...'; append='...' }.

.EXAMPLE
  $conds = @(@{id='control';append=''}, @{id='conciso';append='Responda em 2 frases.'})
  .\Invoke-Suite.ps1 -TaskId sql-index -Prompt 'Explique índices em SQL.' `
    -Conditions $conds -Warmups 2 -Trials 5
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$TaskId,
  [Parameter(Mandatory)][string]$Prompt,
  [Parameter(Mandatory)][object[]]$Conditions,   # @{ id; append }
  [int]$Warmups = 2,
  [int]$Trials = 5,
  [string]$Model = 'claude-sonnet-4-6',
  [string]$Tools = '',
  [string]$PermissionMode = '',
  [double]$MaxBudgetUsd = 0,
  [int]$ThrottleSeconds = 2,
  [string]$ResultsPath = (Join-Path $PSScriptRoot '..\results\results.jsonl'),
  [string]$WorkDir = $PWD.Path
)

$invoke = Join-Path $PSScriptRoot 'Invoke-Trial.ps1'

foreach ($c in $Conditions) {
  Write-Host ("=== Condicao: {0}  (warmup x{1}, medicao x{2}) ===" -f $c.id, $Warmups, $Trials) -ForegroundColor Cyan

  # Aquecimento: cria/esquenta o cache desta condição. Marcado isWarmup => filtrado no resumo.
  for ($w = 1; $w -le $Warmups; $w++) {
    try {
      & $invoke -TaskId $TaskId -ConditionId $c.id -Prompt $Prompt -AppendSystemPrompt ([string]$c.append) `
        -Effort ([string]$c.effort) -ExtraArgs (@($c.extraArgs) | Where-Object { $_ }) `
        -Model $Model -Trial $w -Tools $Tools -PermissionMode $PermissionMode -WorkDir $WorkDir `
        -MaxBudgetUsd $MaxBudgetUsd -ResultsPath $ResultsPath -IsWarmup | Out-Null
      Write-Host ("  warmup {0}/{1} ok" -f $w, $Warmups) -ForegroundColor DarkGray
    } catch { Write-Host ("  warmup {0} FALHA: {1}" -f $w, $_.Exception.Message) -ForegroundColor Yellow }
    Start-Sleep -Seconds $ThrottleSeconds
  }

  # Medição: cache quente e estável.
  for ($t = 1; $t -le $Trials; $t++) {
    try {
      $r = & $invoke -TaskId $TaskId -ConditionId $c.id -Prompt $Prompt -AppendSystemPrompt ([string]$c.append) `
        -Effort ([string]$c.effort) -ExtraArgs (@($c.extraArgs) | Where-Object { $_ }) `
        -Model $Model -Trial $t -Tools $Tools -PermissionMode $PermissionMode -WorkDir $WorkDir `
        -MaxBudgetUsd $MaxBudgetUsd -ResultsPath $ResultsPath
      Write-Host ("  trial {0}/{1}  cost={2}  out={3}  cacheRead={4}  cacheCreate={5}" -f `
        $t, $Trials, $r.totalCostUsd, $r.outputTokens, $r.cacheReadTokens, $r.cacheCreationTokens)
    } catch { Write-Host ("  trial {0} FALHA: {1}" -f $t, $_.Exception.Message) -ForegroundColor Yellow }
    Start-Sleep -Seconds $ThrottleSeconds
  }
}
