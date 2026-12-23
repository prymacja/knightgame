# Generates the full name/patron lookup from the finalized historical source.
# The separate creator JSON retains aliases, curated evidence and cognomens.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSCommandPath
function Clean([string]$s) {
  $s=$s.Trim()
  if($s -match '^(n/a|na|unknown|none|null)$'){return ''}
  return $s
}
$rows=Import-Csv -LiteralPath (Join-Path $root 'saints/male_saints_before_1500_FINAL.csv') -Encoding utf8
$records=@(foreach($row in $rows) {
  $given=Clean $row.given_name
  # Three source records parse the title Pope as the given name; recover the
  # plainly stated names from the original full identity, not a new identity.
  if($given -eq 'Pope' -and $row.name -match '^St\. Pope (\S+)'){$given=$Matches[1]}
  if(!$given -or $given -match '^(pope|the|st|sts|saint|saints|blessed|bishop|archbishop|abbot|priest|monk|hermit|brother|father)$'){throw "Unusable given name for $($row.saint_id)"}
  $subject=(Clean $row.patron_raw) -replace '^(?:patron(?: saint)?\s+)?of\s+',''
  if($subject -match '^against '){$subject=''}
  [ordered]@{
    givenName=$given
    id=$row.saint_id
    name=(Clean $row.name)
    feast=(Clean $row.catholic_feast_raw)
    patronOf=$subject
    status=(Clean $row.status)
    recordType='male_saint_catalog'
    source=(Clean $row.catholic_url)
    birth=(Clean $row.birth_raw)
    death=(Clean $row.death_raw)
  }
})
$json=ConvertTo-Json -InputObject $records -Depth 5 -Compress
[IO.File]::WriteAllText((Join-Path $root 'abbey4/data/patron_catalog.json'),$json+"`n",[Text.UTF8Encoding]::new($false))
Write-Output "Wrote $($records.Count) eligible named records"
