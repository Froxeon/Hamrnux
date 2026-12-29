param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Src,
    [switch]$Freeze,
    [string]$Baseline = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($Baseline -eq "") { $Baseline = Join-Path $PSScriptRoot "期望\基线\语法" }

function Read-Lines([string[]]$raw) {
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($l in $raw) {
        $s = [string]$l
        if ($out.Count -eq 0) { $s = $s.TrimStart([char]0xFEFF) }
        $out.Add($s.TrimEnd())
    }
    while ($out.Count -gt 0 -and $out[$out.Count - 1] -eq '') { $out.RemoveAt($out.Count - 1) }
    return $out
}

function Baseline-Path([string]$file) {
    $rel = [System.IO.Path]::GetRelativePath($Src, $file)
    $rel = $rel.Substring(0, $rel.Length - [System.IO.Path]::GetExtension($rel).Length)
    return (Join-Path $Baseline ($rel.Replace('/', '_').Replace('\', '_') + '.txt'))
}

function Compare-One([string]$file) {
    $name = Split-Path $file -Leaf
    $raw = @(& $Exe $file -I $Src -I "$Src\demo" -I "$root\lib" 2>&1 | ForEach-Object { [string]$_ })
    $exit = $LASTEXITCODE
    $mine = Read-Lines $raw
    $bl = Baseline-Path $file

    if ($Freeze) {
        New-Item -ItemType Directory -Force -Path $Baseline > $null
        $body = @("# exit=$exit") + $mine
        Set-Content -LiteralPath $bl -Value $body -Encoding utf8
        Write-Host ("FREEZE {0}  exit {1}  {2} 行" -f $name, $exit, $mine.Count)
        return $mine.Count
    }

    if (-not (Test-Path -LiteralPath $bl)) {
        Write-Host ("FAIL {0}  缺少基线 {1}" -f $name, $bl)
        return -1
    }
    $all = Read-Lines @(Get-Content -LiteralPath $bl -Encoding utf8)
    if ($all.Count -eq 0 -or -not $all[0].StartsWith("# exit=")) {
        Write-Host ("FAIL {0}  基线格式不对" -f $name)
        return -1
    }
    $wantExit = [int]$all[0].Substring(7)
    $want = @($all | Select-Object -Skip 1)

    if ($wantExit -ne 0) {
        if ($exit -ne 0) {
            Write-Host ("ERR  {0}  基线记录为拒绝（exit={1}），hamr 侧也拒绝（exit={2}）" -f $name, $wantExit, $exit)
            return 1
        }
        Write-Host ("FAIL {0}  基线记录为拒绝，hamr 侧却接受了" -f $name)
        return -1
    }

    if ($exit -ne 0) {
        Write-Host ("FAIL {0}  hamr 侧退出码 {1}" -f $name, $exit)
        foreach ($l in $mine) { Write-Host ("    " + $l) }
        return -1
    }

    $diff = 0
    $max = [Math]::Max($want.Count, $mine.Count)
    for ($i = 0; $i -lt $max; $i++) {
        $a = if ($i -lt $want.Count) { $want[$i] } else { '<无>' }
        $b = if ($i -lt $mine.Count) { $mine[$i] } else { '<无>' }
        if ($a -ne $b) {
            if ($diff -lt 2) {
                Write-Host ("  第 {0} 行不一致:" -f ($i + 1))
                Write-Host ("    基线 = {0}" -f $a)
                Write-Host ("    hamr = {0}" -f $b)
            }
            $diff += 1
        }
    }

    if ($diff -eq 0) {
        Write-Host ("OK   {0}  {1} 行一致" -f $name, $want.Count)
        return $want.Count
    }
    Write-Host ("FAIL {0}  基线 {1} 行 / hamr {2} 行，差异 {3} 处" -f $name, $want.Count, $mine.Count, $diff)
    return -1
}

$files = if (Test-Path -LiteralPath $Src -PathType Container) {
    Get-ChildItem -LiteralPath $Src -Filter *.hamr -Recurse | Where-Object { $_.Name -notlike 'bad_*' } | Sort-Object FullName
} else {
    Get-Item -LiteralPath $Src
}

$total = 0
$bad = 0
foreach ($f in $files) {
    $n = Compare-One $f.FullName
    if ($n -lt 0) { $bad += 1 } else { $total += $n }
}
Write-Output ""
Write-Output ("合计 {0} 个文件、{1} 行一致，{2} 个文件不一致" -f @($files).Count, $total, $bad)
if ($bad -gt 0) { exit 1 }
