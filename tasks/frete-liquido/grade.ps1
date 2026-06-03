<#
.SYNOPSIS
  Grader objetivo da tarefa frete-liquido. Confere o LIQUIDO_TOTAL contra o
  gabarito 5406.75. Tarefa de raciocinio multi-passo — usada para estressar
  levers que reduzem esforco/thinking (ex.: effort-low).

  Gabarito (memoria de calculo):
    F1 1000@300km  -> sem desc -> 1000*0.89 = 890.00
    F2 2000@800km  -> 5%  desc -> 1900*0.89 = 1691.00
    F3 3000@1500km -> 10% desc -> 2700*0.89 = 2403.00
    F4  500@600km  -> 5%  desc ->  475*0.89 =  422.75
    Total = 5406.75
#>
param([Parameter(Mandatory)][string]$Result)

$gabarito = 5406.75

$total = $null
if ($Result -match 'LIQUIDO_TOTAL:\s*([\d.]+)') {
  $v = 0.0
  if ([double]::TryParse($Matches[1], [System.Globalization.NumberStyles]::Float,
        [System.Globalization.CultureInfo]::InvariantCulture, [ref]$v)) { $total = $v }
}

$ok = ($null -ne $total) -and ([math]::Abs($total - $gabarito) -lt 0.01)

[pscustomobject]@{
  score     = [int][bool]$ok
  pass      = [bool]$ok
  detectado = $total
}
