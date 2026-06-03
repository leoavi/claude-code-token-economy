<#
.SYNOPSIS
  Agrega results por (tarefa, condição): qualidade (score) + custo robusto + drivers.
.DESCRIPTION
  Métrica primária = MEDIANA do custo (robusta a outliers de cache). Em baterias
  longas o cache do servidor expira esporadicamente e um trial de medição pega
  cache frio (cacheCreation > 0), inflando a média. A coluna nCold conta esses
  trials frios; medianCostUsd os ignora na prática.

  meanScore aplica a "regra de ouro": um lever só vence se corta custo SEM baixar
  o score. Por padrão filtra warmups e trials com erro.
#>
[CmdletBinding()]
param(
  [string]$ResultsPath = (Join-Path $PSScriptRoot '..\results\results.jsonl'),
  [switch]$IncludeErrors,
  [switch]$IncludeWarmups
)

function Get-Median {
  param([double[]]$Values)
  if (-not $Values -or $Values.Count -eq 0) { return $null }
  $s = @($Values | Sort-Object)
  $n = $s.Count
  if ($n % 2) { return [double]$s[[int](($n - 1) / 2)] }
  return ([double]$s[$n / 2 - 1] + [double]$s[$n / 2]) / 2
}

$rows = Get-Content -LiteralPath $ResultsPath |
  Where-Object { $_.Trim() } |
  ForEach-Object { $_ | ConvertFrom-Json }

if (-not $IncludeWarmups) { $rows = $rows | Where-Object { -not $_.isWarmup } }
if (-not $IncludeErrors)  { $rows = $rows | Where-Object { -not $_.isError } }

$rows | Group-Object { "$($_.taskId)|$($_.conditionId)" } | ForEach-Object {
  $g     = $_.Group
  $costs = @($g.totalCostUsd | ForEach-Object { [double]$_ })
  $cost  = $costs | Measure-Object -Average -StandardDeviation
  $med   = Get-Median -Values $costs
  $out   = $g.outputTokens | Measure-Object -Average
  $cr    = $g.cacheReadTokens | Measure-Object -Average
  $nCold = @($g | Where-Object { [double]$_.cacheCreationTokens -gt 0 }).Count
  $scored    = $g | Where-Object { $null -ne $_.score }
  $meanScore = if ($scored) { [math]::Round([double](($scored.score | Measure-Object -Average).Average), 2) } else { $null }
  [pscustomobject]@{
    task          = $g[0].taskId
    condition     = $g[0].conditionId
    n             = $g.Count
    meanScore     = $meanScore
    medianCostUsd = [math]::Round([double]$med, 5)
    meanCostUsd   = [math]::Round([double]$cost.Average, 5)
    cvPct         = if ($cost.Average) { [math]::Round(100 * [double]$cost.StandardDeviation / [double]$cost.Average, 0) } else { 0 }
    nCold         = $nCold
    meanOutTok    = [math]::Round([double]$out.Average, 1)
    meanCacheRead = [math]::Round([double]$cr.Average, 0)
  }
} | Sort-Object task, condition
