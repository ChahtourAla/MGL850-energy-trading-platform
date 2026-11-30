[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Day,
      [string]$RepositoryPath=(Get-Location).Path,
      [string]$RegistryPath='', [int]$EnergySeed=20271127,
      [switch]$NoBrowser, [switch]$Resume, [ValidateRange(1,10)][int]$MaxGasHBAR=2)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$parsed=[datetime]::MinValue
if (-not [datetime]::TryParseExact($Day,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$parsed) -or $parsed.ToString('yyyy-MM-dd') -cne $Day -or $parsed.AddDays(1) -gt [datetime]::UtcNow.Date) { throw 'A completed UTC calendar date is required.' }
if ($Day -eq '2026-11-10') { throw 'Historical settlement experiment is protected.' }
$repo=(Resolve-Path -LiteralPath $RepositoryPath).Path
$dir=Join-Path $env:LOCALAPPDATA "MGL850\simulation-days\$Day"
$review=Join-Path $dir 'b38-v2-preview.json'
$worker=Join-Path $repo 'apps/backend/scripts/daily-settlement-worker.mjs'
function Run-Node([string[]]$Arguments) {
    & node @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Node worker stopped ($LASTEXITCODE). Preserve all journals and artifacts." }
}
function Wait-Http([string]$Url,[int]$Attempts) {
    for($i=0;$i -lt $Attempts;$i++) {
        try { $r=Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 4; if($r.StatusCode -eq 200){return $true} } catch {}
        Start-Sleep -Seconds 2
    }
    return $false
}
Push-Location $repo
try {
    foreach($f in @('run-daily-matching.ps1','.env','apps/backend/.env','apps/backend/scripts/daily-market-preview.mjs','apps/backend/scripts/daily-market-persistence.mjs','apps/backend/scripts/daily-market-validation.test.mjs','apps/backend/scripts/daily-market-commit-core.test.mjs','apps/backend/scripts/settlement-repository.mjs','apps/backend/scripts/settlement-verification.mjs','apps/backend/scripts/hedera-settlement-client.mjs')) {
        if(-not (Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing prerequisite: $f"}
    }
    if(-not (Test-Path -LiteralPath $worker -PathType Leaf)){throw 'Missing daily settlement worker.'}
    Run-Node @('--check',$worker)
    Run-Node @('--test','apps/backend/scripts/daily-market-validation.test.mjs','apps/backend/scripts/daily-market-commit-core.test.mjs')
    if(-not (Wait-Http 'http://127.0.0.1:3001/health/ready' 1)){
        Start-Process -FilePath 'cmd.exe' -ArgumentList @('/k','pnpm --dir apps/backend start:dev') -WorkingDirectory $repo
        if(-not (Wait-Http 'http://127.0.0.1:3001/health/ready' 30)){throw 'Backend not ready; check local PostgreSQL and NestJS.'}
    }
    if(-not (Test-Path -LiteralPath $review)){
        if(-not $RegistryPath){$RegistryPath=Join-Path $repo 'services/data-generator/output/user-registry.generated.json'}
        $legacy=Join-Path $repo 'run-daily-matching.ps1'
        $common=@{Day=$Day;RegistryPath=$RegistryPath;EnergySeed=$EnergySeed;RepositoryPath=$repo;NoBrowser=$true;NoFrontendAutoStart=$true}
        if(-not (Test-Path -LiteralPath (Join-Path $dir 'preview-manifest.json'))){& $legacy @common -Mode Preview}
        $progress=Join-Path $dir 'progress.json';$complete=$false
        if(Test-Path -LiteralPath $progress){$p=Get-Content -LiteralPath $progress -Raw|ConvertFrom-Json;$complete=(@($p.completedHours).Count -eq 24 -and @($p.completedHours|Where-Object{-not $_.energyImported -or -not $_.matchingCommitted}).Count -eq 0)}
        if(-not $complete){& $legacy @common -Mode CommitMatching}
    }
    $nodeEnv=@('--env-file=.env','--env-file=apps/backend/.env')
    Run-Node ($nodeEnv+@('apps/backend/scripts/daily-market-preview.mjs',"--day=$Day"))
    $r=Get-Content -LiteralPath $review -Raw|ConvertFrom-Json
    $digest=[string]$r.reviewDigest
    if($digest -cnotmatch '^0x[0-9a-f]{64}$' -or $r.day -cne $Day){throw 'Invalid reviewed digest'}
    Write-Host "Reviewed day: $Day | allocations: $($r.summary.allocations) | TEUSD base units: $($r.summary.totalBaseUnits)"
    Write-Host "Review manifest: $review"
    $r.summary | ConvertTo-Json -Depth 6 | Write-Host
    $phrase="SETTLE_TESTNET_$Day"
    if((Read-Host "Authorize reviewed market persistence and simulated-wallet Testnet payments (max $MaxGasHBAR HBAR gas ceiling per transaction; no minting). Type $phrase") -cne $phrase){throw 'Approval declined'}
    Run-Node ($nodeEnv+@('apps/backend/scripts/daily-market-persistence.mjs',"--day=$Day",'--mode=commit',"--confirm=$digest"))
    $oldGas=$env:DAILY_MAX_GAS_HBAR; $oldBroadcast=$env:B28_ENABLE_TESTNET_BROADCAST; $oldCustody=$env:B28_ALLOW_SIMULATED_CUSTODIAL_SIGNING
    try {
        $env:B28_ENABLE_TESTNET_BROADCAST='I_ACCEPT_TESTNET_TRANSACTION_COSTS'
        $env:B28_ALLOW_SIMULATED_CUSTODIAL_SIGNING='YES'
        $env:DAILY_MAX_GAS_HBAR=[string]$MaxGasHBAR
        if($Resume){
            $lock=Join-Path $env:LOCALAPPDATA 'mgl850-b33\full-day-payment.lock'
            if(Test-Path -LiteralPath $lock){
                $lockText=[IO.File]::ReadAllText($lock)
                $prior=$lockText|ConvertFrom-Json
                if($prior.day -cne $Day){throw 'Recovery lock belongs to a different day'}
                if(Get-Process -Id ([int]$prior.pid) -ErrorAction SilentlyContinue){throw 'Prior lock PID is active; stop and investigate'}
                Run-Node ($nodeEnv+@($worker,'--mode=reconcile',"--approved=$review","--confirm=$digest"))
                if([IO.File]::ReadAllText($lock) -cne $lockText){throw 'Recovery lock changed during reconciliation'}
                $archive="$lock.reconciled.$([guid]::NewGuid().ToString('N'))"
                Move-Item -LiteralPath $lock -Destination $archive
                Write-Host "Reconciled lock archived: $archive"
            } else { Run-Node ($nodeEnv+@($worker,'--mode=reconcile',"--approved=$review","--confirm=$digest")) }
        }
        Run-Node ($nodeEnv+@($worker,'--mode=settle',"--approved=$review","--confirm=$digest"))
    } finally {
        $env:DAILY_MAX_GAS_HBAR=$oldGas
        $env:B28_ENABLE_TESTNET_BROADCAST=$oldBroadcast
        $env:B28_ALLOW_SIMULATED_CUSTODIAL_SIGNING=$oldCustody
    }
    $audit=Get-Content -LiteralPath (Join-Path $dir 'b38-full-settlement-audit.json') -Raw|ConvertFrom-Json
    if($audit.day -cne $Day -or $audit.reviewDigest -cne $digest -or $audit.confirmed -ne $r.summary.allocations -or $audit.totalBaseUnits -cne $r.summary.totalBaseUnits){throw 'Settlement audit mismatch'}
    $keyLines=@([IO.File]::ReadAllLines((Join-Path $repo '.env'))|Where-Object{$_ -match '^TRADING_API_READ_ADMIN_KEY='})
    if($keyLines.Count -ne 1){throw 'Missing dashboard read key; payments may already be confirmed.'}
    $key=$keyLines[0].Substring('TRADING_API_READ_ADMIN_KEY='.Length).Trim().Trim('"').Trim("'")
    $coverage=Invoke-RestMethod -Uri "http://127.0.0.1:3001/internal/v2/demo/day-coverage?day=$Day" -Headers @{'x-trading-read-key'=$key} -TimeoutSec 30
    if($coverage.utcDay -cne $Day -or $coverage.summary.importedHours -ne 24 -or $coverage.summary.b12RunHours -ne 24 -or $coverage.summary.b12Matches -ne $audit.confirmed -or $coverage.summary.v2Allocations -ne $audit.confirmed -or $coverage.summary.recordedProofs -ne $audit.confirmed){throw 'Dashboard coverage mismatch; do not repeat payments.'}
    $users=Invoke-RestMethod -Uri 'http://127.0.0.1:3001/internal/v2/demo/users' -Headers @{'x-trading-read-key'=$key} -TimeoutSec 30
    if(@($users.users).Count -ne 12){throw 'Unexpected dashboard household count'}
    $url="http://localhost:3000/?day=$Day&userId=$($users.users[0].userId)"
    Write-Host "PAYMENTS VERIFIED: $($audit.confirmed) | base units $($audit.totalBaseUnits)" -ForegroundColor Green
    Write-Host "Evidence: $dir\b38-full-settlement-audit.json"
    if(-not $NoBrowser){
        if(-not (Wait-Http 'http://127.0.0.1:3000/' 1)){Start-Process -FilePath 'cmd.exe' -ArgumentList @('/k','pnpm --dir apps/frontend dev') -WorkingDirectory $repo}
        if(Wait-Http 'http://127.0.0.1:3000/' 30){Start-Process $url}else{Write-Warning 'Payments verified, but frontend did not start.'}
    }
    Write-Host "Dashboard: $url"
} finally {Pop-Location}
