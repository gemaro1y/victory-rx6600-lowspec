# Starts the title with the AMD profiles of this fork (README.md, "Radeon launch profiles").
#   scripts\play-amd.ps1 -Exe <path of your own copy's executable> -Profile Stable
# Stable and Performance run the Series S (1280x720) with ray tracing off: the
# frame pace is at least 60 a second (VICTORY_TITLE_FPS=off leaves the title's
# own 30), the card's own memory is budgeted at 6.75 GiB (VICTORY_VRAM_BUDGET_MB
# overrides, 0 is the system's figure), and, where the ambient stand-in serves,
# the title's screen-probe resolve is left out (VICTORY_AMBIENT_RESOLVE_RUN=1
# runs it). Both profiles keep the texture-wait and indirect safeguards;
# opt into the faster paths one by one with -More (see the note in the
# script). -Fsr4K wants the official AMD DX12 upscaler in -FidelityFxDir:
# FSR 4.1.2, or 3.x on a card of RDNA 2.
param(
    [Parameter(Mandatory)][string]$Exe,
    [ValidateSet('Stable', 'Performance', 'Fsr4K')][string]$Profile = 'Stable',
    [string]$FidelityFxDir
)

$ErrorActionPreference = 'Stop'
$options = @{
    Exe = (Resolve-Path -LiteralPath $Exe).Path
    Console = 'series-s'
    More = @{
        VICTORY_INDIRECT_WINDOW = '0'
        VICTORY_TEXTURE_NO_WAIT = '0'
    }
}

switch ($Profile) {
    'Stable' { $options.Safe = $true }
    'Performance' {
        # Both profiles keep the safeguards (the texture pass waits for the
        # title's memory, the indirect counts are checked whole). They are
        # worth a test on a fast machine: on the RX 6600 of this writer, the
        # indirect window measured ten times cheaper a frame (the offline
        # bench `cargo test -p victory-gpu --release --lib indirect::bench --
        # --ignored`), so try them one by one with -More, on the watch for
        # artefacts and device errors.
    }
    'Fsr4K' {
        $options.Console = 'series-x'
        $options.Safe = $true
        $options.Fsr4K = 'performance'
        if ($FidelityFxDir) {
            $env:VICTORY_FIDELITYFX_DIR = (Resolve-Path -LiteralPath $FidelityFxDir).Path
        }
        if (-not $env:VICTORY_FIDELITYFX_DIR) {
            throw 'Set -FidelityFxDir to the folder containing the official AMD DX12 upscaler.'
        }
        $dll = Join-Path $env:VICTORY_FIDELITYFX_DIR 'amd_fidelityfx_upscaler_dx12.dll'
        if (-not (Test-Path -LiteralPath $dll -PathType Leaf)) {
            throw "AMD DX12 upscaler not found at $dll"
        }
    }
}

Write-Host "Victory AMD: $Profile ($($options.Console))"
& (Join-Path $PSScriptRoot 'play.ps1') @options
exit $LASTEXITCODE
