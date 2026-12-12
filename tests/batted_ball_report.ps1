# Summarise hit rates by batted-ball type from --log output files.
# Usage: powershell -File tests\batted_ball_report.ps1 log1.txt log2.txt ...
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Files)

$rows = @()
foreach ($f in $Files) {
    $pending = $null
    foreach ($line in Get-Content $f) {
        if ($line -match 'BATTED la=(-?\d+) ev=([\d.]+) land=([\d.]+) hang=([\d.]+)') {
            $pending = [pscustomobject]@{ la = [int]$Matches[1]; ev = [double]$Matches[2]; land = [double]$Matches[3]; hang = [double]$Matches[4] }
        } elseif ($line -match 'foul' -and $pending) {
            $pending = $null
        } elseif ($line -match 'AB_RESULT (\w+) base=(\d)' -and $pending) {
            $pending | Add-Member result $Matches[1]
            $pending | Add-Member base ([int]$Matches[2])
            $rows += $pending
            $pending = $null
        }
    }
}

function Kind($la) {
    if ($la -lt 10) { 'GB' } elseif ($la -lt 25) { 'LD' } elseif ($la -lt 50) { 'FB' } else { 'PU' }
}

"{0,-6}{1,6}{2,8}{3,8}" -f 'type', 'n', 'hit%', 'HR'
foreach ($k in 'GB', 'LD', 'FB', 'PU') {
    $g = @($rows | Where-Object { (Kind $_.la) -eq $k })
    if ($g.Count -eq 0) { continue }
    $hits = @($g | Where-Object { $_.result -ne 'OUT' }).Count
    $hr = @($g | Where-Object { $_.result -eq 'HR' }).Count
    "{0,-6}{1,6}{2,8:P0}{3,8}" -f $k, $g.Count, ($hits / $g.Count), $hr
}
$inplay = @($rows | Where-Object { $_.result -ne 'HR' })
$safe = @($inplay | Where-Object { $_.result -eq 'SAFE' }).Count
"BABIP (no HR): {0:N3} over {1} balls in play" -f ($safe / [math]::Max(1, $inplay.Count)), $inplay.Count
