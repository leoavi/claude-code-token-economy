<#
.SYNOPSIS
  Grader objetivo da tarefa agentica explorar-logs. Confere o ID do registro
  CRITICO detectado contra o gabarito (4432). Score binario.
#>
param([Parameter(Mandatory)][string]$Result)

$gabarito = 4432
$id = if ($Result -match 'ID:\s*(\d+)') { [int]$Matches[1] } else { $null }
$ok = ($id -eq $gabarito)

[pscustomobject]@{
  score       = [int][bool]$ok
  pass        = [bool]$ok
  idDetectado = $id
}
