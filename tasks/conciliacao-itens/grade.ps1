<#
.SYNOPSIS
  Grader objetivo da tarefa conciliacao-itens. Compara o conjunto de ids
  não conciliados detectado com o gabarito (102, 105, 106). Score binário.
#>
param([Parameter(Mandatory)][string]$Result)

$gabarito = @(102, 105, 106)

$nums = @()
if ($Result -match 'NAO_CONCILIADOS:\s*([\d,\s]+)') {
  $nums = $Matches[1] -split '[,\s]+' |
    Where-Object { $_ -match '^\d+$' } |
    ForEach-Object { [int]$_ } |
    Sort-Object -Unique
}

$ok = (($nums -join ',') -eq ($gabarito -join ','))

[pscustomobject]@{
  score      = [int][bool]$ok
  pass       = [bool]$ok
  detectados = ($nums -join ',')
}
