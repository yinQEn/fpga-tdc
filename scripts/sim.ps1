param(
    [string]$VivadoBin = '',
    [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
if (!$VivadoBin) { $VivadoBin = Split-Path -Parent (Get-Command xvlog.bat -CommandType Application).Source }
$VivadoBin = (Resolve-Path -LiteralPath $VivadoBin).Path
$glbl = Join-Path (Split-Path -Parent $VivadoBin) 'data\verilog\src\glbl.v'
$root = Split-Path -Parent $PSScriptRoot
if (!$OutDir) { $OutDir = Join-Path $root ('build\sim-' + (Get-Date -Format 'yyyyMMdd-HHmmss')) }
$OutDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir)
if (Test-Path -LiteralPath $OutDir) { throw "Output directory already exists: $OutDir" }
$rtl = @(Get-ChildItem -LiteralPath (Join-Path $root 'rtl') -File -Filter '*.sv' | Sort-Object Name | Select-Object -ExpandProperty FullName)
$tb = Join-Path $root 'sim\tb_tdc.sv'
New-Item -ItemType Directory -Path $OutDir | Out-Null
Push-Location -LiteralPath $OutDir
try {
    & (Join-Path $VivadoBin 'xvlog.bat') -sv @rtl $tb $glbl
    if ($LASTEXITCODE -ne 0) { throw 'xvlog failed' }
    & (Join-Path $VivadoBin 'xelab.bat') -L unisims_ver -L unimacro_ver -debug typical work.tb_tdc work.glbl -s tdc_sim
    if ($LASTEXITCODE -ne 0) { throw 'xelab failed' }
    # XSim embeds the batch path in Tcl. Keep that argument free of backslashes.
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'capture.tcl') -Destination 'capture.tcl'
    & (Join-Path $VivadoBin 'xsim.bat') tdc_sim -tclbatch capture.tcl -wdb batch.wdb -log sim.log
    if ($LASTEXITCODE -ne 0) { throw 'xsim failed' }
    $lines = Get-Content -LiteralPath sim.log
    foreach ($test in @('DECODER','METER','RECOVERY','CORE','TDC_ALL')) {
        if (!($lines -match ('^PASS_' + $test + '($| )'))) { throw "Missing PASS_$test" }
    }
    if (($lines -match '^\s*(Fatal|Error)\s*:') -or !($lines -match '^PASS_CORE pairs=1000 timeouts=1')) {
        throw 'Check sim.log for failed results'
    }
    if (!(Test-Path -LiteralPath 'batch.vcd') -or (Get-Item -LiteralPath 'batch.vcd').Length -lt 4096) {
        throw 'Missing waveform output'
    }
    Write-Host "Verified simulation in $OutDir"
} finally { Pop-Location }
