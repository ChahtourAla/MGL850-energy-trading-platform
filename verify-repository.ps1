[CmdletBinding()]
param([string]$Day='2026-11-20',[switch]$OfflineOnly)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
function Run([string]$Command,[string[]]$Arguments){
    Write-Host "=== $Command $($Arguments -join ' ') ===" -ForegroundColor Cyan
    & $Command @Arguments
    if($LASTEXITCODE -ne 0){throw "Validation failed: $Command (exit $LASTEXITCODE)"}
}
$root=$PSScriptRoot
Push-Location $root
$oldPython=$env:B21_PYTHON
$oldPath=$env:PYTHONPATH
try {
    # All tests below are offline or mocked except the explicitly read-only final audit.
    # Do not run a real settlement, reconciliation write, or database reset during cleanup verification.
    $python=Join-Path $root '.venv\Scripts\python.exe'
    if(-not(Test-Path -LiteralPath $python)){ $python=(Get-Command python -ErrorAction Stop).Source }
    $env:B21_PYTHON=$python
    $env:PYTHONPATH=(@((Join-Path $root 'packages/shared/python'),(Join-Path $root 'services/data-generator'),(Join-Path $root 'services/matching-engine'),$oldPath)|Where-Object { $_ }) -join [IO.Path]::PathSeparator
    foreach($testDir in @('services/data-generator/tests','services/matching-engine/tests','packages/shared/python/tests','packages/shared/tests')){
        Run $python @('-m','pytest','-q',$testDir)
    }
    $nodeTests=@(Get-ChildItem -Path 'apps/backend/scripts','tools','packages/shared/tests','tests' -Filter '*.test.mjs' -File | Sort-Object FullName | ForEach-Object {$_.FullName})
    Run 'node' (@('--experimental-strip-types','--test','--test-concurrency=2')+$nodeTests)
    $tracked=@(git ls-files -- '*.mjs' '*.ps1')
    if($LASTEXITCODE -ne 0){throw 'Cannot inspect tracked source'}
    foreach($path in $tracked){
        if($path.EndsWith('.mjs')){ & node --check $path; if($LASTEXITCODE -ne 0){throw "Syntax failure: $path"} }
        else {
            $tokens=$null;$errors=$null
            [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $path),[ref]$tokens,[ref]$errors)|Out-Null
            if(@($errors).Count -gt 0){throw "PowerShell syntax failure: $path : $($errors[0].Message)"}
        }
    }
    Run 'pnpm' @('--dir','apps/backend','build')
    Run 'pnpm' @('--dir','apps/backend','test')
    Run 'pnpm' @('--dir','apps/frontend','exec','tsc','--noEmit')
    # Explicitly local simulated network, only pure contract suites, no database fixture tests.
    Run 'pnpm' @('--dir','packages/contracts','exec','hardhat','test','--network','hardhatMainnet','test/Deployment.ts','test/EnergyTradingDirectSettlement.ts','test/EnergyTradingEscrow.ts','test/SecurityHardening.ts','test/TestEnergyUSD.ts')
    Run 'git' @('diff','--cached','--check')
    if(-not $OfflineOnly){
        $dir=Join-Path $env:LOCALAPPDATA "MGL850\simulation-days\$Day"
        $review=Join-Path $dir 'b38-v2-preview.json'
        $priorAudit=Join-Path $dir 'b38-full-settlement-audit.json'
        if(-not(Test-Path -LiteralPath $review) -or -not(Test-Path -LiteralPath $priorAudit)){throw 'Existing settled-day review/audit required. Do not create a new simulation for this validation.'}
        $manifest=Get-Content -LiteralPath $review -Raw|ConvertFrom-Json
        $prior=Get-Content -LiteralPath $priorAudit -Raw|ConvertFrom-Json
        if($manifest.day -cne $Day -or $prior.day -cne $Day -or $prior.reviewDigest -cne $manifest.reviewDigest -or $prior.confirmed -ne $manifest.summary.allocations -or $prior.totalBaseUnits -cne $manifest.summary.totalBaseUnits){throw 'Existing evidence mismatch'}
        $digest=[string]$manifest.reviewDigest
        # Read-only replay compares against the existing review manifest byte-for-byte.
        Run 'node' @('--env-file=.env','--env-file=apps/backend/.env','apps/backend/scripts/daily-market-preview.mjs',"--day=$Day")
        $result=@(& node --env-file=.env --env-file=apps/backend/.env apps/backend/scripts/daily-settlement-worker.mjs --mode=audit "--approved=$review" "--confirm=$digest")
        if($LASTEXITCODE -ne 0){throw 'Read-only settlement audit failed. Do not broadcast or reset.'}
        $result|Write-Host
        $summaryLines=@($result|Where-Object{$_ -like 'SUMMARY *'})
        if($summaryLines.Count -ne 1){throw 'Missing unique settlement summary'}
        $summary=$summaryLines[0].Substring(8)|ConvertFrom-Json
        if($summary.confirmed -ne $manifest.summary.allocations -or $summary.allocations -ne $manifest.summary.allocations -or $summary.baseUnits -cne $manifest.summary.totalBaseUnits -or $summary.eligible -ne 0 -or $summary.resume -ne 0 -or $summary.noBlockchainWrites -ne $true){throw 'Historical settlement coverage mismatch'}
        Write-Host "PASS: Existing $($summary.confirmed) settlements verified; $($summary.baseUnits) base units; no broadcasts." -ForegroundColor Green
    }
    Write-Host 'PASS: Repository validation completed.' -ForegroundColor Green
} finally {
    $env:B21_PYTHON=$oldPython
    $env:PYTHONPATH=$oldPath
    Pop-Location
}
