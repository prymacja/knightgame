# Mirror shared sources into the independent Godot project after editing abbey4.
$ErrorActionPreference = 'Stop'
$target = Split-Path -Parent $PSScriptRoot
$source = Join-Path (Split-Path -Parent $target) 'abbey4'
Copy-Item -LiteralPath (Join-Path $source 'art/shield.png') -Destination (Join-Path $target 'art/shield.png')
foreach ($file in 'north.gd','blade.gd','overlay.gd','tuning.gd','tube.gdshader','lantern.gdshader','paving.gd') {
    Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $target $file)
}
Copy-Item -LiteralPath (Join-Path $source 'abbey.gd') -Destination (Join-Path $target 'combat.gd')
foreach ($file in 'controls.gd','passages.gd','lighting.gd') {
    $text = Get-Content -LiteralPath (Join-Path $source "tools/$file") -Raw
    $text.Replace('abbey.tscn','vigil.tscn') | Set-Content -LiteralPath (Join-Path $PSScriptRoot $file) -Encoding utf8 -NoNewline
}
