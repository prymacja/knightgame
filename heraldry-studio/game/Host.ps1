param([long] $Window, [string] $Session)
$ErrorActionPreference = 'Stop'
try {
    $core = Join-Path $PSScriptRoot 'webview2\Microsoft.Web.WebView2.Core.dll'
    Add-Type -Path $core
    Add-Type -Path (Join-Path $PSScriptRoot 'Host.cs') -ReferencedAssemblies $core,System.Windows.Forms,System.Drawing
    [StudioHost]::Run([IntPtr]$Window, $Session, $PSScriptRoot)
} catch {
    [IO.File]::WriteAllText((Join-Path $Session 'error.txt'), $_.Exception.ToString())
    exit 1
}
