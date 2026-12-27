param(
    [string] $GodotPath,
    [switch] $Verify,
    [switch] $ListTests,
    [switch] $StartupProbe
)

$ErrorActionPreference = 'Stop'
$project = $PSScriptRoot
$startupWatch = [Diagnostics.Stopwatch]::StartNew()
$previousStartupTrace = $env:KNIGHTGAME_STARTUP_TRACE
$startupTrace = $null
function Write-StartupPhase([string] $Phase) {
    if (-not $startupTrace) { return }
    try {
        $line = '{0} launcher_ms={1} {2}' -f [DateTime]::UtcNow.ToString('o'), $startupWatch.ElapsedMilliseconds, $Phase
        [IO.File]::AppendAllText($startupTrace, $line + [Environment]::NewLine)
        if ($StartupProbe) { Write-Host $line }
    } catch { } # Diagnostics must not block launch.
}
$previousSettlementVerify = $env:KNIGHTGAME_VERIFY_SETTLEMENTS
if ($Verify) { $env:KNIGHTGAME_VERIFY_SETTLEMENTS = "1" }

try {
    if (-not (Test-Path -LiteralPath (Join-Path $project 'project.godot') -PathType Leaf)) {
        throw 'project.godot was not found beside the launcher.'
    }

    if ($StartupProbe -and ($Verify -or $ListTests)) { throw '-StartupProbe is an ordinary launch only.' }
    if (-not $Verify -and -not $ListTests) {
        try {
            $cacheDirectory = Join-Path $project '.godot'
            [void][IO.Directory]::CreateDirectory($cacheDirectory)
            $startupTrace = Join-Path $cacheDirectory 'launcher-startup-last.log'
            [IO.File]::WriteAllText($startupTrace, '')
            $env:KNIGHTGAME_STARTUP_TRACE = $startupTrace
            Write-StartupPhase 'launcher_begin'
        } catch { $startupTrace = $null }
    }

    # Existing explicit checks retain their special arguments and dependency
    # order; the discovery pass below covers every additional *_test.gd.
    $invokedTests = @{}
    $manifestPath = Join-Path $project 'tools/test_inventory.json'
    $gpuOnly = @{}
    $headlessTimeouts = @{}
    if ($Verify -or $ListTests) {
        $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
        foreach ($entry in $manifest.headless_timeouts) {
            if ($entry.script -notmatch '^[A-Za-z0-9_]+_test\.gd$' -or
                -not (Test-Path -LiteralPath (Join-Path $project ('tools/' + $entry.script)) -PathType Leaf) -or
                $headlessTimeouts.ContainsKey($entry.script) -or -not $entry.reason -or $entry.seconds -lt 180 -or $entry.seconds -gt 900) {
                throw "Invalid headless test timeout override: $($entry.script)"
            }
            $headlessTimeouts[$entry.script] = [int]$entry.seconds
        }
        $graphicalNames = @{}
        foreach ($entry in $manifest.graphical) {
            if ($entry.script -notmatch '^[A-Za-z0-9_]+_test\.gd$' -or
                -not (Test-Path -LiteralPath (Join-Path $project ('tools/' + $entry.script)) -PathType Leaf)) {
                throw "Invalid graphical test inventory entry: $($entry.script)"
            }
            if ($graphicalNames.ContainsKey($entry.script) -or -not $entry.reason -or -not $entry.expected) { throw "Duplicate or incomplete graphical test entry: $($entry.script)" }
            $graphicalNames[$entry.script] = $true
            if ($entry.gpu_only) {
                if ($gpuOnly.ContainsKey($entry.script) -or -not $entry.reason) { throw "Duplicate or unexplained GPU-only test: $($entry.script)" }
                $gpuOnly[$entry.script] = $entry.reason
            }
        }
    }

    if ($ListTests) {
        $discovered = @(Get-ChildItem -LiteralPath (Join-Path $project 'tools') -Filter '*_test.gd' -File | Sort-Object Name)
        foreach ($test in $discovered) {
            if ($gpuOnly.ContainsKey($test.Name)) { Write-Host "GRAPHICAL ONLY $($test.Name) -- $($gpuOnly[$test.Name])" }
            elseif ($graphicalNames.ContainsKey($test.Name)) { Write-Host "HEADLESS + GRAPHICAL $($test.Name)" }
            else { Write-Host "HEADLESS $($test.Name)" }
        }
        Write-Host "Regression inventory: $($discovered.Count) discovered; $($discovered.Count - $gpuOnly.Count) headless; $($gpuOnly.Count) graphical-only."
        exit 0
    }

    $candidates = New-Object 'System.Collections.Generic.List[string]'

    function Add-GodotCandidate([string] $path) {
        if (-not $path -or -not (Test-Path -LiteralPath $path -PathType Leaf)) { return }
        $file = Get-Item -LiteralPath $path
        if ($file.Extension -ieq '.exe' -and -not $candidates.Contains($file.FullName)) {
            $candidates.Add($file.FullName)
        }
    }

    function Add-GodotFolder([string] $folder) {
        if (-not $folder -or -not (Test-Path -LiteralPath $folder -PathType Container)) { return }
        Get-ChildItem -LiteralPath $folder -Filter 'Godot*.exe' -File -ErrorAction SilentlyContinue |
            Sort-Object @{ Expression = { $_.BaseName -like '*_console' } }, Name |
            ForEach-Object { Add-GodotCandidate $_.FullName }
    }

    if ($GodotPath -and -not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
        throw "The specified Godot executable does not exist: $GodotPath"
    }
    foreach ($location in @($GodotPath, $env:GODOT_BIN, $env:GODOT_PATH)) {
        if ($location -and (Test-Path -LiteralPath $location -PathType Container)) {
            Add-GodotFolder $location
        } else {
            Add-GodotCandidate $location
        }
    }

    function Get-GodotVersion([string] $path) {
        $process = $null
        try {
            $info = New-Object System.Diagnostics.ProcessStartInfo
            $info.FileName = $path
            $info.Arguments = '--version'
            $info.UseShellExecute = $false
            $info.CreateNoWindow = $true
            $info.RedirectStandardOutput = $true
            $info.RedirectStandardError = $true
            $process = [Diagnostics.Process]::Start($info)
            $output = $process.StandardOutput.ReadToEndAsync()
            $errors = $process.StandardError.ReadToEndAsync()
            if (-not $process.WaitForExit(10000)) {
                $process.Kill()
                return $null
            }
            if ($process.ExitCode -eq 0) { return $output.Result.Trim() }
        } catch {
            return $null
        } finally {
            if ($process) { $process.Dispose() }
        }
    }

    # Probe configured candidates first. A known valid executable avoids
    # enumerating the desktop, Downloads, installation directories and
    # every PATH entry on every launch. Keep the same priority order and
    # full executable-version check as before; no validation is skipped.
    $checkedCandidates = @{}
    function Find-GodotCandidate {
        foreach ($candidate in $candidates) {
            if ($checkedCandidates.ContainsKey($candidate)) { continue }
            $checkedCandidates[$candidate] = $true
            $candidateVersion = Get-GodotVersion $candidate
            if ($candidateVersion -match '^4\.(\d+)\.' -and [int]$Matches[1] -ge 8) {
                return @{ Path = $candidate; Version = $candidateVersion }
            }
        }
        return $null
    }

    $selectedEngine = Find-GodotCandidate
    # Explicit file/folder arguments and configured paths still win. For
    # repeated automatic launches, reuse the previously discovered path
    # instead of walking folders (including unavailable PATH drives).
    # Run the same executable-version probe; missing/stale paths fall back.
    $autoEnginePath = Join-Path $project '.godot/launcher-engine-path.txt'
    if (-not $selectedEngine -and -not $Verify -and (Test-Path -LiteralPath $autoEnginePath -PathType Leaf)) {
        try {
            Add-GodotCandidate ([IO.File]::ReadAllText($autoEnginePath).Trim())
            $selectedEngine = Find-GodotCandidate
            if ($selectedEngine) { Write-StartupPhase 'engine_path_cache_hit' }
        } catch { }
    }
    $autoDiscovered = $false
    if (-not $selectedEngine) {
        $parent = Split-Path -Parent $project
        $searchFolders = @($project, $parent, (Split-Path -Parent $parent),
                [Environment]::GetFolderPath('DesktopDirectory'),
                (Join-Path $env:USERPROFILE 'Downloads'),
                (Join-Path $env:LOCALAPPDATA 'Programs\Godot'),
                (Join-Path $env:ProgramFiles 'Godot'))
        foreach ($folder in $searchFolders + ($env:Path -split ';')) {
            Add-GodotFolder $folder.Trim('"')
            $selectedEngine = Find-GodotCandidate
            if ($selectedEngine) { $autoDiscovered = $true; break }
        }
    }
    $engine = $null
    if ($selectedEngine) {
        $engine = $selectedEngine.Path
        $version = $selectedEngine.Version
    }
    if (-not $engine) {
        throw 'Godot 4.8 or newer was not found. Set GODOT_BIN to the full path of the Godot executable, then run Play.cmd again.'
    }

    if ($autoDiscovered -and -not $Verify) {
        try { [IO.File]::WriteAllText($autoEnginePath, $engine) } catch { }
    }

    $arguments = @('--path', ('"' + $project + '"'))

    function Invoke-GodotCheck([string] $Name, [string[]] $Options, [string] $Expected = '', [switch] $ReturnOutput, [string] $ProbeProject) {
        $timeoutSeconds = 180
        # Large repositories on Windows can spend longer than 15 seconds
        # reading exact hashes (especially under realtime scanning).
        # A premature timeout caused a full editor import and then
        # discarded the attestation again. Keep the watchdog, allow slow IO.
        if ($ReturnOutput) { $timeoutSeconds = 60 }
        if ($Verify) {
            $scriptIndex = [Array]::IndexOf($Options, '--script')
            if ($scriptIndex -ge 0) {
                $scriptName = Split-Path -Leaf $Options[$scriptIndex + 1]
                if ($gpuOnly.ContainsKey($scriptName)) { throw "GPU-only test $scriptName cannot be run headlessly." }
                $invokedTests[$scriptName] = $true
                if ($headlessTimeouts.ContainsKey($scriptName)) { $timeoutSeconds = $headlessTimeouts[$scriptName] }
            }
        }
        $stdout = [IO.Path]::GetTempFileName()
        $stderr = [IO.Path]::GetTempFileName()
        $runArguments = $arguments
        $workingDirectory = $project
        if ($ProbeProject) {
            $runArguments = @('--path', ('"' + $ProbeProject + '"'))
            $workingDirectory = $ProbeProject
        }
        $process = Start-Process -FilePath $engine -ArgumentList ($runArguments + $Options) -WorkingDirectory $workingDirectory -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
        $null = $process.Handle
        if (-not $process.WaitForExit($timeoutSeconds * 1000)) {
            $process.Kill()
            if ($ReturnOutput) {
                Write-StartupPhase "$Name timeout"
                $process.WaitForExit()
                Remove-Item -LiteralPath $stdout, $stderr -ErrorAction SilentlyContinue
                return ''
            }
            throw "$Name timed out after $timeoutSeconds seconds. Logs: $stdout and $stderr"
        }
        $process.WaitForExit()
        $output = [IO.File]::ReadAllText($stdout) + [Environment]::NewLine + [IO.File]::ReadAllText($stderr)
        $output = $output -replace '\x1B\[[0-?]*[ -/]*[@-~]', ''
        if ($process.ExitCode -ne 0 -or $output -match '(?m)^\s*(SCRIPT ERROR:|ERROR:|FAIL\b)' -or
                ($Expected -and -not $output.Contains($Expected))) {
            if ($ReturnOutput) {
                Write-StartupPhase "$Name failed (exit $($process.ExitCode))"
                Remove-Item -LiteralPath $stdout, $stderr -ErrorAction SilentlyContinue
                return ''
            }
            Write-Host ($output -split "\r?\n" | Select-Object -Last 25 | Out-String)
            throw "$Name failed with exit code $($process.ExitCode). Logs: $stdout and $stderr"
        }
        Remove-Item -LiteralPath $stdout, $stderr
        if ($ReturnOutput) { return $output }
    }

    Write-Host "Using Godot $version"
    Write-StartupPhase "engine_selected version=$version"

    # A running game does not import a clean source project. Keep the
    # ordinary fast path native: only inspect small import declarations and
    # the actual named products, never hash the assets or open an editor
    # merely to verify a warm launch. This is a readiness check, not a byte
    # attestation. The full import and test discovery still run on -Verify.
    function Test-ResourceCacheReady {
        $cache = Join-Path $project '.godot'
        $imported = Join-Path $cache 'imported'
        foreach ($name in @('uid_cache.bin', 'global_script_class_cache.cfg')) {
            $required = Join-Path $cache $name
            if (-not [IO.File]::Exists($required) -or ([IO.FileInfo]::new($required)).Length -le 0) { return $false }
        }
        if (-not [IO.Directory]::Exists($imported)) { return $false }
        # Enumerating product names once avoids per-product content reads.
        $files = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($file in ([IO.DirectoryInfo]::new($imported)).EnumerateFiles()) {
            if ($file.Length -gt 0) { [void]$files.Add($file.Name) }
        }
        $declarations = 0
        $folders = @($project) + @([IO.Directory]::EnumerateDirectories($project) | Where-Object { [IO.Path]::GetFileName($_) -ne '.godot' })
        foreach ($folder in $folders) {
            $search = if ($folder -eq $project) { [IO.SearchOption]::TopDirectoryOnly } else { [IO.SearchOption]::AllDirectories }
            foreach ($declaration in [IO.Directory]::EnumerateFiles($folder, '*.import', $search)) {
                $declarations++
                $text = [IO.File]::ReadAllText($declaration)
                $entry = [regex]::Match($text, '(?m)^dest_files=\[(?<paths>[^\r\n]*)\]\s*$')
                if (-not $entry.Success) { return $false }
                $targets = [regex]::Matches($entry.Groups['paths'].Value, '"res://\.godot/imported/(?<file>[^"/]+)"')
                if ($targets.Count -eq 0) { return $false }
                foreach ($target in $targets) {
                    if (-not $files.Contains($target.Groups['file'].Value)) { return $false }
                }
            }
        }
        return $declarations -gt 0
    }

    function Import-ProjectResources {
        # Godot's headless editor can reject a restricted Windows profile
        # while writing its own editor-settings safe-save. Only the editor
        # import subprocess uses a fresh writable profile; restore the real
        # environment before the game starts, so user:// saves/settings are
        # never redirected or deleted. Imported resources remain in project.
        $importProfile = Join-Path ([IO.Path]::GetTempPath()) ('Abbey4-editor-import-' + [guid]::NewGuid().ToString('N'))
        $oldAppData = $env:APPDATA
        $oldLocalAppData = $env:LOCALAPPDATA
        try {
            $env:APPDATA = Join-Path $importProfile 'Roaming'
            $env:LOCALAPPDATA = Join-Path $importProfile 'Local'
            [void][IO.Directory]::CreateDirectory($env:APPDATA)
            [void][IO.Directory]::CreateDirectory($env:LOCALAPPDATA)
            Write-Host 'Preparing project resources...'
            Write-StartupPhase 'cache_miss_import_begin'
            Invoke-GodotCheck 'Resource import' @('--headless', '--editor', '--import')
            if (-not (Test-ResourceCacheReady)) { throw 'Godot import did not produce the required project caches.' }
            Write-StartupPhase 'import_complete'
        } finally {
            $env:APPDATA = $oldAppData
            $env:LOCALAPPDATA = $oldLocalAppData
            Remove-Item -LiteralPath $importProfile -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    $importedThisLaunch = $false
    if ($Verify -or -not (Test-ResourceCacheReady)) {
        Import-ProjectResources
        $importedThisLaunch = $true
    } else {
        Write-StartupPhase 'cache_ready'
    }

    if ($Verify) {
        Write-Host 'Checking demo startup...'
        Invoke-GodotCheck 'Launch check' @('--headless', '--fixed-fps', '60', '--quit-after', '300', '--script', 'res://tools/launch_check.gd') 'Abbey4 launch check passed'
        Write-Host 'Checking game flow...'
        # Pre-generation runs in real wall-clock time, not simulated frames.
        # The test quits itself; Invoke-GodotCheck already has a 180s watchdog.
        Invoke-GodotCheck 'Two-tier native pixel font check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/alagard_font_test.gd') 'Alagard font audit: 11 checks; 0 failures'
        Invoke-GodotCheck 'Menu bitmap font scale and fullscreen check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/menu_resize_test.gd') 'Menu resize audit: 13 checks; 0 failures'
        Invoke-GodotCheck 'Pointed color picker mask and settings padding' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/pointed_picker_padding_test.gd') 'Pointed picker and padding audit: 8 checks; 0 failures'
        Invoke-GodotCheck 'Heraldry palette alignment and bounded town crest check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/heraldry_palette_test.gd') 'Heraldry palette audit: 8 checks; 0 failures'
        Invoke-GodotCheck 'Shared menu theme and hover check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/menu_theme_test.gd') 'Menu theme audit:'
        Invoke-GodotCheck 'Main menu Codex, HUD type and plain close controls' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/ui_polish_test.gd') '0 failures'
        Invoke-GodotCheck 'Settlement heading font and half-opacity close controls' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/map_heading_close_test.gd') 'Map heading and close audit: 10 checks; 0 failures'
        Invoke-GodotCheck 'Native title tapestry artwork check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/menu_tapestry_test.gd') 'Menu tapestry audit: 20 checks, failures 0'
        Invoke-GodotCheck 'Remappable controls and alternate pickup check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/controls_test.gd') 'Controls audit failures 0'
        Invoke-GodotCheck 'Game-flow check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/game_flow.gd') 'PASS Navigation opens tavern in the current run'
        Invoke-GodotCheck 'Cognomen deck numeric seed and simplified Creator check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/creator_ui_polish_test.gd') 'Creator UI polish audit: 14 checks; 0 failures'
        Invoke-GodotCheck 'Live Creator identity and directional appearance' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/creator_live_preview_test.gd') 'Creator live preview audit:'
        Invoke-GodotCheck 'Complete medieval name and patronage selector check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/creator_patronage_test.gd') 'Creator patronage audit failures 0'
        Invoke-GodotCheck 'Shared God mode check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/god_mode_test.gd') 'failures 0'
        Invoke-GodotCheck 'Round wooden shield native art and wooden-class combat check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/round_wooden_shield_test.gd') 'failures 0'
        Invoke-GodotCheck 'Shield bash input, contact and knockback check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/shield_bash_test.gd') 'failures 0'
        Write-Host 'Checking cold and warm floor loading...'
        Invoke-GodotCheck 'Floor loading check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/floor_loading_test.gd') 'Floor loading audit failures 0'
        Write-Host 'Checking combined combat and equipment expansion...'
        Invoke-GodotCheck 'Major expansion integration check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/major_expansion_integration.gd') 'Major expansion integration failures 0'
        Invoke-GodotCheck 'Spear/mace live contact check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/spear_mace_test.gd', '--', '--live-only') '; failures 0'
        Invoke-GodotCheck 'Mace contact-capped recoil trail check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/mace_recoil_trail_test.gd') 'failures 0'
        Invoke-GodotCheck 'Atomic compact save compatibility and latency check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/run_store_latency_test.gd') 'failures 0'
        Invoke-GodotCheck 'Combat impact latency and double-click input check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/combat_latency_test.gd') 'failures 0'
        Invoke-GodotCheck 'Baked combat geometry and cold/warm attack frame audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/combat_frame_cost_test.gd') 'Combat frame cache audit 313 checks; failures 0'
        Invoke-GodotCheck 'Spear carry and low thrust raster check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/thrust_pose_test.gd') 'failures 0'
        Invoke-GodotCheck 'Wardrobe near-arm and north walk check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/wardrobe_near_arm_test.gd') 'failures 0'
        Invoke-GodotCheck 'Native ordered wardrobe stack check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/wardrobe_stack_render_test.gd') 'failures 0'
        Invoke-GodotCheck 'South shield rim, weapon axes and foreground sword trail check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/south_shield_depth_test.gd') 'failures 0'
        Invoke-GodotCheck 'Continuous thrust aim and contact check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/continuous_aim_test.gd') 'failures 0'
        Invoke-GodotCheck 'Manual lantern wick toggle check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/lantern_toggle_test.gd') 'Lantern toggle audit: 1089 checks, failures 0'
        Invoke-GodotCheck 'Mounted lantern art and light check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/mounted_lantern_test.gd') 'Mounted lantern failures 0'
        Invoke-GodotCheck 'Cowl shoulder coverage and mounted lantern directional depth' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/cowl_lantern_depth_test.gd') 'failures 0'
        Invoke-GodotCheck 'Player directional equipment light check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/hero_equipment_light_test.gd') 'failures 0'
        Write-Host 'Checking surface travel and inventory spawner...'
        Invoke-GodotCheck 'World map terrain traversal and border check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/world_v4.gd') 'World map audit failures 0'
        Invoke-GodotCheck 'Town and village wandering residents and temporary crests' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/settlement_population_test.gd') 'Settlement population audit 88 checks; failures 0'
        Invoke-GodotCheck 'Surface travel check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/surface_travel_test.gd') 'Surface travel audit failures 0'
        Invoke-GodotCheck 'Pushable local resident contact check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/settlement_contact_test.gd') 'failures 0'
        Invoke-GodotCheck 'Overland day and night wash check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/world_daynight_test.gd') 'failures 0'
        Invoke-GodotCheck 'Direct surface location entry, shops and encounter Navigation' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/surface_entry_navigation_test.gd') 'failures 0'
        Invoke-GodotCheck 'Follower Tavern hiring and save persistence' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/follower_roster_test.gd') 'failures 0'
        Invoke-GodotCheck 'Surface followers breadcrumb and camp composition' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/surface_party_test.gd') 'Surface party audit 25 checks, 0 failures'
        Invoke-GodotCheck 'Dungeon follower targeting combat and calm-floor regroup' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/follower_party_test.gd') 'failures 0'
        Invoke-GodotCheck 'Named dog recruitment native combat and persistence' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/hire_dog_test.gd') 'failures 0'
        Invoke-GodotCheck 'Native pole weapon art and contact geometry' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/pole_weapon_art_test.gd') 'failures 0'
        Invoke-GodotCheck 'Halberd, axe, and orange hit effects integration' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/weapon_expansion_test.gd') 'failures 0'
        Invoke-GodotCheck 'New weapon detached Studio Test actions' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/new_weapon_studio_test.gd') 'failures 0'
        Invoke-GodotCheck 'Follower exact native contact and visual rasters' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/follower_contact_test.gd') 'Follower exact raster audit: 480 checks, failures 0'
        Invoke-GodotCheck 'Shared knight cache native equivalence and cold/warm timing' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/shared_knight_cache_test.gd') 'Shared cache checks: 1089 failures: 0'
        Invoke-GodotCheck 'Shared knight cache crest, lantern, eviction and pressure edges' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/shared_knight_cache_test.gd', '--', '--edge-only') 'Shared cache edge checks: 28201 failures: 0'
        Invoke-GodotCheck 'Mounted contact sweep and reticle alignment' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/mounted_contact_test.gd') 'Mounted contact audit: 18 checks, 0 failures'
        Invoke-GodotCheck 'Wilderness encounter native terrain art and combat' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/wilderness_encounter_test.gd') 'failures 0'
        Invoke-GodotCheck 'Held contextual censer swing and release' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/censer_repeat_test.gd') 'Censer repeat audit: 22 checks, 0 failures'
        Invoke-GodotCheck 'Ordinary hare one-hit weapon hunting' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/hare_one_hit_test.gd') 'Hare one-hit audit: 33 checks, 0 failures'
        Invoke-GodotCheck 'Incidental huntable wildlife and rare killer hare' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/ambient_wildlife_test.gd') 'Ambient wildlife audit: 36 checks, 0 failures'
        Invoke-GodotCheck 'Wilderness V binding loot checkpoint and exact world return' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/encounter_flow_test.gd') 'Wilderness encounter flow audit: 22 checks, failures 0'
        Invoke-GodotCheck 'Inventory spawner and icon check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/inventory_spawner_test.gd', '--', '--icons-ready') 'Inventory/Spawner failures: 0'
        Invoke-GodotCheck 'Ctrl quantity and right-aligned EQ gold check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/item_spawner_quantity_test.gd') 'failures 0'
        Invoke-GodotCheck 'Ordered equipment model and save migration check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/equipment_layers_test.gd') 'failures 0'
        Invoke-GodotCheck 'Dynamic Head and Body column drag check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/equipment_columns_test.gd') 'failures 0'
        Invoke-GodotCheck 'Fixed equipment silhouette and Navigation-only spawner check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/equipment_preview_test.gd') 'failures 0'
        Invoke-GodotCheck 'Equipment gesture and persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/equipment_consumption_test.gd') 'failures 0'
        Invoke-GodotCheck 'Isolated Sprite Studio sandbox and save isolation check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/studio_save.gd') 'Sprite Studio isolation audit 29 checks; failures 0'
        Invoke-GodotCheck 'Elderly Studio right-hand cane and directional shuffle check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/elderly_studio_test.gd') 'Elderly studio audit:'
        Invoke-GodotCheck 'Female Studio body and eight-direction dress check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/female_studio_test.gd') 'Female studio audit failures 0'
        Invoke-GodotCheck 'Female lowered dress neckline across motion and headings' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/female_neckline_test.gd') 'Female neckline audit 7 checks, 0 failures'
        Invoke-GodotCheck 'Female narrow apron and four-frame idle audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/female_apron_idle_test.gd') 'Female apron/idle audit 10 checks, 0 failures'
        Invoke-GodotCheck 'Female apron veil cowl habit and pendant layer check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/female_clothing_test.gd') '0 failures'
        Invoke-GodotCheck 'Female hairstyles and cardinal limb audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/female_hair_test.gd') 'Female hair audit failures 0'
        Invoke-GodotCheck 'Female walking apron hair cowl veil and pendant projection' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/female_pose_refinement_test.gd') '0 failures'
        Invoke-GodotCheck 'Character Creator medieval bowl and tonsure audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/creator_bowl_hair_test.gd') 'Creator bowl hair audit:'
        Invoke-GodotCheck 'Layered Sprite Studio selection check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/studio_layers_test.gd') 'failures 0'
        Invoke-GodotCheck 'Rear diagonal long hair and neutral grey hair audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/rear_hair_test.gd') '0 failures'
        Invoke-GodotCheck 'Elderly front-draped hair and cane gait audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/elderly_front_hair_test.gd') '0 failures'
        Invoke-GodotCheck 'Elderly front braid and cane-hand depth audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/elderly_braid_overlap_test.gd') '0 failures'
        Invoke-GodotCheck 'Shared natural cloth palette and coat audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/natural_cloth_test.gd') 'Natural cloth audit: 21 checks; failures 0'
        Invoke-GodotCheck 'Rotating visual enemy spawner check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/enemy_spawner_test.gd') 'failures 0'
        Invoke-GodotCheck 'Oil drag refill check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/oil_drag_test.gd') '0 failures'
        Invoke-GodotCheck 'Native item icon check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/item_icons_test.gd') '0 failures'
        Invoke-GodotCheck 'Native jewelry atlas, ring cap, cross layers and saves' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/jewelry_test.gd') 'failures 0'
        Invoke-GodotCheck 'Gem inventory palette and registration check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/gem_icons_test.gd') 'Gem inventory audit: 84 checks, failures 0'
        Invoke-GodotCheck 'Canonical monk and nun habit palette check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/habit_palette_test.gd') 'failures 0'
        Invoke-GodotCheck 'Clerical clothing and tattered robes check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/garment_test.gd') 'failures 0'
        Invoke-GodotCheck 'Dungeon-only light depletion and monk shoulder fit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/ground_light_habit_test.gd') 'Ground light and habit fit audit: 110 checks, failures 0'
        Invoke-GodotCheck 'Cassock coherent walk hem stable neck and profile pendant' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/cassock_walk_test.gd') 'failures 0'
        Invoke-GodotCheck 'Native eight-direction prayer, sitting and transition poses' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/rest_poses_test.gd') 'failures 0'
        Invoke-GodotCheck 'Native eight-direction weapon at-ease pose audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/at_ease_pose_test.gd') 'failures 0'
        Invoke-GodotCheck 'Opt-in ordinary knight visual review comparison' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/wardrobe_review_test.gd') 'failures 0'
        Invoke-GodotCheck 'At-ease inactivity timer and town knight rest audit' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/at_ease_runtime_test.gd') 'failures 0'
        Invoke-GodotCheck 'Layered independent hood and dye check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/hood_test.gd') 'failures 0'
        Write-Host 'Checking themed floors and persistent loot...'
        Invoke-GodotCheck 'Dungeon progression check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/dungeon_progression_test.gd') '0 failures'
        Invoke-GodotCheck 'Nine-floor layout, navigation and persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/nine_floor_test.gd') 'Nine floor audit:'
        Invoke-GodotCheck 'Irregular dungeon topology, exterior gates and floor persistence' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/irregular_layout_test.gd') 'failures 0'
        Invoke-GodotCheck 'Recovered Drake atlas check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/drake_atlas_test.gd') '0 failures'
        Invoke-GodotCheck 'Recovered enemy AI, native contact and persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/recovered_enemy_test.gd') 'failures 0'
        Invoke-GodotCheck 'Enemy material identity and recoil heading check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/enemy_visual_regression.gd') 'failures 0'
        Invoke-GodotCheck 'Dynamic enemy shadow binding check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/enemy_shadow_binding_test.gd') 'failures 0'
        Invoke-GodotCheck 'Consistent action hint check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/action_hint_test.gd') 'failures 0'
        Invoke-GodotCheck 'Mouse sensitivity and native cursor alignment check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/mouse_sensitivity_test.gd') 'failures 0'
        Invoke-GodotCheck 'Global menu reticle check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/game_pointer_test.gd') 'failures 0'
        Invoke-GodotCheck 'High-gain pointer stress and isolated test-area aim' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/pointer_motion_stress_test.gd') 'failures 0'
        Invoke-GodotCheck 'Enemy loot and floor persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/corpse_loot_test.gd') 'Corpse loot audit failures 0'
        Invoke-GodotCheck 'Native destructible contact, debris, shadow and persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/dungeon_props_test.gd') 'Dungeon props runtime failures 0'
        Invoke-GodotCheck 'Native chapel, open cells and legacy gate persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/special_rooms_test.gd') 'Special room checks 99 failures 0'
        Invoke-GodotCheck 'Breakable loot rarity and locked chest check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/prop_loot_balance_test.gd') 'failures 0'
        Invoke-GodotCheck 'Tattered loot marker pulse and hint check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/loot_marker_test.gd') 'failures 0'
        Invoke-GodotCheck 'Enemy-sized species-pigment bursts and save persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/enemy_gore_test.gd') 'failures 0'
        Invoke-GodotCheck 'Selective loot tooltip and partial persistence check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/selective_loot_test.gd') 'failures 0'
        Invoke-GodotCheck 'Fresh process enemy loot resume check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/corpse_loot_test.gd', '--', 'resume') 'Corpse loot resume audit failures 0'
        Invoke-GodotCheck 'Combat polish check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/combat_polish_test.gd') '0 failures'
        Invoke-GodotCheck 'Dungeon camp check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/dungeon_camp_test.gd') '0 failures'
        Invoke-GodotCheck 'Optional bonfire candidate atlas and default check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/bonfire_alternatives_preview.gd') 'Bonfire alternatives audit failures 0'
        Invoke-GodotCheck 'Boulder candle support and wick projection check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/boulder_candles_test.gd') 'failures 0'
        Invoke-GodotCheck 'First-floor roof fissures, puddles and daylight check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/roof_fissures_test.gd') 'failures 0'
        Invoke-GodotCheck 'Reactive water and blood footstep check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/puddle_footsteps_test.gd') 'failures 0'
        Invoke-GodotCheck 'Heraldic inventory check' @('--headless', '--fixed-fps', '60', '--script', 'res://tools/heraldic_inventory_test.gd') '0 failures'
        # No test with the *_test.gd contract is omitted by manual list drift.
        # Tests requiring a real renderer are explicitly delegated to the
        # graphical runner in dungeon-shader-check.yml, never marked passed here.
        $discovered = @(Get-ChildItem -LiteralPath (Join-Path $project 'tools') -Filter '*_test.gd' -File | Sort-Object Name)
        foreach ($test in $discovered) {
            if ($gpuOnly.ContainsKey($test.Name)) {
                Write-Host "GRAPHICAL ONLY (delegated): $($test.Name) -- $($gpuOnly[$test.Name])"
                continue
            }
            if ($invokedTests.ContainsKey($test.Name)) { continue }
            Write-Host "Discovered regression: $($test.Name)"
            Invoke-GodotCheck $test.Name @('--headless', '--fixed-fps', '60', '--script', ('res://tools/' + $test.Name))
        }
        $headlessCount = @($discovered | Where-Object { $invokedTests.ContainsKey($_.Name) }).Count
        if ($headlessCount + $gpuOnly.Count -ne $discovered.Count) { throw 'Regression inventory incomplete.' }
        Write-Host "Regression inventory: $($discovered.Count) discovered; $headlessCount headless; $($gpuOnly.Count) graphical-only."
        Write-Host 'All Abbey4 checks passed.'
        exit 0
    }

    Write-Host 'Starting Abbey4...'
    $launchArguments = $arguments
    if ($StartupProbe) { $launchArguments += @('--headless', '--quit-after', '6') }
    Write-StartupPhase 'game_launch'
    $game = Start-Process -FilePath $engine -ArgumentList $launchArguments -WorkingDirectory $project -Wait -PassThru
    $reachedMenu = $startupTrace -and (Test-Path -LiteralPath $startupTrace -PathType Leaf) -and (Select-String -LiteralPath $startupTrace -Pattern 'game_menu_ready' -Quiet)
    # A nonzero initialization exit can also indicate stale/corrupt cache
    # bytes despite the structural fast check. A probe additionally knows
    # whether the menu was reached even if Godot returned exit code 0.
    # Retry only once, and never relaunch a game that displayed its menu.
    if (-not $importedThisLaunch -and -not $reachedMenu -and ($game.ExitCode -ne 0 -or $StartupProbe)) {
        Write-StartupPhase 'cache_repair_after_start_failure'
        Import-ProjectResources
        Write-StartupPhase 'game_launch'
        $game = Start-Process -FilePath $engine -ArgumentList $launchArguments -WorkingDirectory $project -Wait -PassThru
    }
    if ($game.ExitCode -ne 0) {
        throw "Godot exited with code $($game.ExitCode)."
    }
    if ($StartupProbe) {
        if (-not $startupTrace -or -not (Test-Path -LiteralPath $startupTrace) -or
            -not (Select-String -LiteralPath $startupTrace -Pattern 'game_menu_ready' -Quiet)) {
            throw 'The ordinary launcher did not reach the actual menu.'
        }
        Get-Content -LiteralPath $startupTrace
    }
} catch {
    Write-Host "Abbey4 could not start. $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
finally {
    $env:KNIGHTGAME_STARTUP_TRACE = $previousStartupTrace
    if ($Verify) { $env:KNIGHTGAME_VERIFY_SETTLEMENTS = $previousSettlementVerify }
}
