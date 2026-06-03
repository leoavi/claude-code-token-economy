<#
.SYNOPSIS
  Grader objetivo da tarefa faturamento-filial. Recebe o texto de resposta do
  Claude e retorna score binário (0/1). Sem viés: compara com gabarito calculado.
#>
param([Parameter(Mandatory)][string]$Result)

$gabaritoFilial = 'Joinville'
$gabaritoTotal  = 29050.00

$filial = if ($Result -match 'FILIAL:\s*([\p{L}]+)') { $Matches[1].Trim() } else { '' }

$total = $null
if ($Result -match 'TOTAL:\s*([\d.]+)') {
  $parsed = 0.0
  if ([double]::TryParse($Matches[1], [System.Globalization.NumberStyles]::Float,
        [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) { $total = $parsed }
}

$ok = ($filial -ieq $gabaritoFilial) -and ($null -ne $total) -and ([math]::Abs($total - $gabaritoTotal) -lt 0.01)

[pscustomobject]@{
  score          = [int][bool]$ok
  pass           = [bool]$ok
  filialDetectada = $filial
  totalDetectado  = $total
}
