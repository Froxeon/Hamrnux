param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Src,
    [switch]$Freeze,
    [string]$Baseline = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($Baseline -eq "") { $Baseline = Join-Path $PSScriptRoot "期望\基线\诊断.txt" }

function Run-One([string]$tool, [string]$path) {
    $lines = @(& $tool $path -I $Src 2>&1 | ForEach-Object { [string]$_ })
    $code = $LASTEXITCODE
    $n = 0
    foreach ($l in $lines) { if ($l -match 'error:') { $n += 1 } }
    return [pscustomobject]@{ 计数 = $n; 退出 = $code }
}

$files = Get-ChildItem (Join-Path $Src 'bad_*.hamr') | Sort-Object Name

if ($Freeze) {
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($f in $files) {
        $m = Run-One $Exe $f.FullName
        $lines.Add(("{0}`t{1}`t{2}" -f $f.Name, $m.计数, $m.退出))
        Write-Host ("FREEZE {0}  {1} 条错误，退出码 {2}" -f $f.BaseName, $m.计数, $m.退出)
    }
    $dir = Split-Path $Baseline -Parent
    New-Item -ItemType Directory -Force -Path $dir > $null
    Set-Content -LiteralPath $Baseline -Value $lines -Encoding utf8
    Write-Output ''
    Write-Output ("已冻结 {0} 个反例" -f $files.Count)
    exit 0
}

if (-not (Test-Path -LiteralPath $Baseline)) {
    Write-Host ("FAIL 缺少基线 {0}" -f $Baseline)
    exit 1
}
$want = @{}
foreach ($l in (Get-Content -LiteralPath $Baseline -Encoding utf8)) {
    if ($l -match '^(.+?)\t(\d+)\t(-?\d+)$') { $want[$Matches[1]] = @([int]$Matches[2], [int]$Matches[3]) }
}

$ok = 0
$bad = 0
foreach ($f in $files) {
    $name = $f.BaseName
    if (-not $want.ContainsKey($f.Name)) {
        Write-Host ("FAIL {0}  基线里没有这一项" -f $name)
        $bad += 1
        continue
    }
    $m = Run-One $Exe $f.FullName
    $w = $want[$f.Name]
    if ($w[0] -eq $m.计数 -and $w[1] -eq $m.退出) {
        Write-Host ("OK   {0}  {1} 条错误，退出码 {2}" -f $name, $m.计数, $m.退出)
        $ok += 1
    } else {
        Write-Host ("FAIL {0}  基线 {1} 条 / 退出 {2}；hamr {3} 条 / 退出 {4}" -f $name, $w[0], $w[1], $m.计数, $m.退出)
        $bad += 1
    }
}
Write-Output ''
Write-Output ("合计 {0} 个反例、{1} 个一致，{2} 个不一致" -f @($files).Count, $ok, $bad)
if ($bad -gt 0) { exit 1 }
