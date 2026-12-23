# Rebuild the hiring-name pool from the same historical sources used by
# Character Creator. The all-saints master is needed for female saints.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSCommandPath
function Eligible-Given([object]$row) {
  $given=([string]$row.given_name).Trim() -replace '\d+$','' # source disambiguation suffix: Zachary2 -> Zachary
  if($given -eq 'Pope' -and $row.name -match '^St\. Pope (\S+)'){$given=$Matches[1]}
  if(!$given -or $given -match '^(n/a|na|unknown|none|null|pope|the|st|sts|saint|saints|blessed|bishop|archbishop|abbot|priest|monk|hermit|brother|father|sister|mother|jesus)$'){return ''}
  if($given -notmatch '^[\p{L}\p{M}]+$'){throw "Unexpected non-name source value for $($row.saint_id): $given"}
  return $given
}
$maleRows=@(Import-Csv -LiteralPath (Join-Path $root 'saints/male_saints_before_1500_FINAL.csv') -Encoding utf8)
$femaleRows=@(Import-Csv -LiteralPath (Join-Path $root 'saints/saints_master_FINAL.csv') -Encoding utf8 | Where-Object {
  $_.gender -eq 'female' -and $_.status -eq 'saint' -and $_.birth_before_1500_evidence
})
# The master record C2608 is named Carpus; its source biography identifies
# him as bishop, and the female opening-role evidence describes Agathonica,
# a companion. Exclude the misassigned record, not other ambiguous names.
$femaleRows=@($femaleRows | Where-Object saint_id -ne 'C2608')
$male=@($maleRows | ForEach-Object {Eligible-Given $_} | Where-Object {$_} | Sort-Object -Unique -Culture en-US)
$female=@($femaleRows | ForEach-Object {Eligible-Given $_} | Where-Object {$_} | Sort-Object -Unique -Culture en-US)
if($male.Count -lt 1000 -or $female.Count -lt 250){throw "Unexpectedly small historical hiring pool"}
$result=[ordered]@{
  sources=@('saints/male_saints_before_1500_FINAL.csv','saints/saints_master_FINAL.csv')
  cutoff='Birth before 1500, or death-before-1500 evidence when birth is unknown. Saint-status, distinct given names.'
  male_record_count=$maleRows.Count
  female_record_count=$femaleRows.Count
  female_excluded_ids=@('C2608')
  male=$male
  female=$female
}
$json=ConvertTo-Json -InputObject $result -Depth 4 -Compress
[IO.File]::WriteAllText((Join-Path $root 'abbey4/data/hire_names.json'),$json+"`n",[Text.UTF8Encoding]::new($false))
Write-Output "Wrote $($male.Count) male and $($female.Count) female historical given names"
