<#
.SYNOPSIS
  Grader objetivo da tarefa rateio-proporcional. Confere os 3 valores rateados
  contra o gabarito (A=2000, B=3000, C=5000). Score binário.
#>
param([Parameter(Mandatory)][string]$Result)

$gab = @{ A = 2000.00; B = 3000.00; C = 5000.00 }

function Get-Val([string]$label, [string]$text) {
  if ($text -match "$label`:\s*([\d.]+)") {
    $v = 0.0
    if ([double]::TryParse($Matches[1], [System.Globalization.NumberStyles]::Float,
          [System.Globalization.CultureInfo]::InvariantCulture, [ref]$v)) { return $v }
  }
  return $null
}

$a = Get-Val 'A' $Result
$b = Get-Val 'B' $Result
$c = Get-Val 'C' $Result

$ok = ($null -ne $a -and [math]::Abs($a - $gab.A) -lt 0.01) -and
      ($null -ne $b -and [math]::Abs($b - $gab.B) -lt 0.01) -and
      ($null -ne $c -and [math]::Abs($c - $gab.C) -lt 0.01)

[pscustomobject]@{
  score = [int][bool]$ok
  pass  = [bool]$ok
  a     = $a
  b     = $b
  c     = $c
}
