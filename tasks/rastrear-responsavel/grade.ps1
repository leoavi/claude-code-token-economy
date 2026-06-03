<#
.SYNOPSIS
  Grader objetivo da tarefa agentica pesada rastrear-responsavel. Confere se a
  resposta nomeia o responsavel correto (Mariana Costa, da filial Itajai onde esta
  o registro CRITICO). Score binario.
#>
param([Parameter(Mandatory)][string]$Result)

$ok = ($Result -match 'Mariana\s+Costa')

[pscustomobject]@{
  score = [int][bool]$ok
  pass  = [bool]$ok
}
