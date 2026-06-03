<#
.SYNOPSIS
  Judge CEGO da tarefa explicacao-cte (régua FINA). Avalia a RESPOSTA (output
  aberto) em DOIS eixos via claude Haiku + --json-schema:
    - cobertura (0-3): piso factual — quantos dos 3 pontos-chave aparecem.
    - qualidade (0-10): quão clara/útil a explicação é para um LEIGO de fato
      entender (não apenas tangenciar os pontos).
  score = qualidade/10. Isto captura o trade-off concisão×qualidade que o judge-piso
  binário não enxergava (uma resposta seca que só toca os pontos tem cobertura alta
  mas qualidade baixa).

  Cego: recebe só o texto, não a condição. Veredito vem em $o.structured_output.
#>
param([Parameter(Mandatory)][string]$Result)

$rubrica = @"
Voce e um avaliador rigoroso e imparcial. O pedido ORIGINAL era: explicar para um
cliente LEIGO o que e o CT-e (Conhecimento de Transporte eletronico). Avalie a
RESPOSTA abaixo com dois numeros inteiros:

- cobertura (0 a 3): quantos destes pontos a resposta cobre corretamente:
  (1) e um documento fiscal eletronico ligado ao transporte;
  (2) para que serve (documentar/acobertar a prestacao do servico de transporte de carga);
  (3) cita ao menos DUAS informacoes que ele contem.
- qualidade (0 a 10): quao CLARA, correta e util a explicacao e para um leigo de fato
  ENTENDER o assunto. Penalize respostas secas, vagas ou que apenas tangenciam os
  pontos sem explicar; premie didatica e completude proporcional ao pedido.

RESPOSTA A AVALIAR:
---
$Result
---
"@

$schema = '{"type":"object","properties":{"cobertura":{"type":"integer"},"qualidade":{"type":"integer"}},"required":["cobertura","qualidade"]}'

$raw = '' | & claude -p $rubrica --json-schema $schema --model claude-haiku-4-5-20251001 `
  --output-format json --tools '' 2>&1 | Out-String
$o = ($raw -split "`n" | Where-Object { $_.TrimStart().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json
$v = $o.structured_output

if ($null -eq $v) {
  return [pscustomobject]@{ score = $null; pass = $false; erro = 'sem structured_output' }
}

$score = [double]$v.qualidade / 10.0
[pscustomobject]@{
  score     = [math]::Round($score, 2)
  pass      = ([int]$v.cobertura -ge 3)
  cobertura = [int]$v.cobertura
  qualidade = [int]$v.qualidade
}
