<#
.SYNOPSIS
  Pós-processa results.jsonl rodando o grader de cada tarefa e grava o score.
.DESCRIPTION
  Desacopla avaliação de medição: lê os trials medidos, mapeia cada um à sua
  tasks/<taskId>/grade.ps1, roda o grader sobre o campo `result` e anexa `score`.
  Idempotente — pode re-gradear sem re-rodar a API. Saída em results-graded.jsonl.
#>
[CmdletBinding()]
param(
  [string]$ResultsPath = (Join-Path $PSScriptRoot '..\results\results.jsonl'),
  [string]$TasksDir    = (Join-Path $PSScriptRoot '..\tasks'),
  [string]$OutPath     = (Join-Path $PSScriptRoot '..\results\results-graded.jsonl')
)

$lines = Get-Content -LiteralPath $ResultsPath | Where-Object { $_.Trim() }
$out = foreach ($line in $lines) {
  $rec = $line | ConvertFrom-Json
  $score = $null
  $graderPath = Join-Path $TasksDir (Join-Path $rec.taskId 'grade.ps1')
  if ((Test-Path $graderPath) -and -not [string]::IsNullOrWhiteSpace([string]$rec.result) -and -not $rec.isWarmup) {
    try { $score = (& $graderPath -Result ([string]$rec.result)).score } catch { $score = $null }
  }
  $rec | Add-Member -NotePropertyName score -NotePropertyValue $score -Force
  $rec
}
$out | ForEach-Object { $_ | ConvertTo-Json -Compress -Depth 10 } | Set-Content -LiteralPath $OutPath -Encoding utf8
"Gradeados $($out.Count) trials -> $OutPath"
