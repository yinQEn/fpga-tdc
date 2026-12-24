param(
    [string]$VivadoBin = '',
    [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
if (!$VivadoBin) { $VivadoBin = Split-Path -Parent (Get-Command vivado.bat -CommandType Application).Source }
$VivadoBin = (Resolve-Path -LiteralPath $VivadoBin).Path
$root = Split-Path -Parent $PSScriptRoot
if (!$OutDir) { $OutDir = Join-Path $root ('build\run-' + (Get-Date -Format 'yyyyMMdd-HHmmss')) }
$OutDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir)
if (Test-Path -LiteralPath $OutDir) { throw "Output directory already exists: $OutDir" }
$sim = Join-Path $OutDir 'sim'
$hw = Join-Path $OutDir 'hardware'
& (Join-Path $PSScriptRoot 'sim.ps1') -VivadoBin $VivadoBin -OutDir $sim
Push-Location -LiteralPath $OutDir
try {
    & (Join-Path $VivadoBin 'vivado.bat') -mode batch -notrace -source (Join-Path $PSScriptRoot 'build.tcl') -tclargs $hw
    if ($LASTEXITCODE -ne 0) { throw 'Vivado failed. See vivado.log' }
    if (!(Select-String -LiteralPath 'vivado.log' -Pattern '^PASS_TDC_BUILD' -Quiet)) { throw 'Hardware validation incomplete' }
    if (Select-String -LiteralPath 'vivado.log' -Pattern '^(ERROR|CRITICAL WARNING):' -Quiet) { throw 'Review critical Vivado messages' }
    Write-Host "Open $hw\project\tdc_core.xpr"
} finally { Pop-Location }
