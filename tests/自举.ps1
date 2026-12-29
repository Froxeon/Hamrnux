# 自举闭环验证：C++ 版 hnxc 编译 Hamrnux 版编译器 → 自研后端直接出 exe → 用它编译自己 → 两代汇编、两代 exe 都必须逐字节相同（全链路不借道 g++）
#
# 用法：
#   pwsh tests\自举.ps1
#   pwsh tests\自举.ps1 -Exe bin\hnxc.exe -Src tests
#
# 判定三件事：
#   1. 三代输出一致：hnxc --asm、第一代（代码.exe）自编译、第二代（SR1.exe）自编译，逐字节相同
#   2. 固定点：SR1 编出的 SR2 与 SR1 逐字节相同（汇编与 exe 两级都验），说明编译器稳定复现自己
#   3. 程序能跑：SR1.exe 对 tests\代码.hamr 退出码 0
param(
    [string]$Exe = '',
    [string]$Src = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($Exe -eq '') { $Exe = Join-Path $root 'bin\hnxc.exe' }
if ($Src -eq '') { $Src = Join-Path $root 'tests' }
if (-not (Test-Path -LiteralPath $Exe)) {
    Write-Host ("FAIL 找不到编译器 {0}" -f $Exe)
    exit 1
}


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

function First-Diff([string[]]$a, [string[]]$b) {
    $max = [Math]::Max($a.Count, $b.Count)
    for ($i = 0; $i -lt $max; $i++) {
        $x = if ($i -lt $a.Count) { $a[$i] } else { '<无>' }
        $y = if ($i -lt $b.Count) { $b[$i] } else { '<无>' }
        if ($x -ne $y) {
            Write-Host ("  第 {0} 行不一致:" -f ($i + 1))
            Write-Host ("    前 = {0}" -f $x)
            Write-Host ("    后 = {0}" -f $y)
            return $i + 1
        }
    }
    return 0
}

$work = Join-Path $env:TEMP 'hnxreg\selfhost'
New-Item -ItemType Directory -Force -Path $work > $null

$driver = Join-Path $Src '代码.hamr'
if (-not (Test-Path -LiteralPath $driver)) {
    Write-Host ("FAIL 找不到自举源 {0}" -f $driver)
    exit 1
}


$bad = 0

# 第一代：用 hnxc 编出 Hamrnux 版编译器
$gen1 = Join-Path $work '代码.exe'
$b = & $Exe $driver -I $Src -o $gen1 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host ("FAIL 第一代编译失败: {0}" -f (($b | Select-Object -Last 3) -join ' / '))
    exit 1
}
Write-Host 'OK   第一代 代码.exe 由 hnxc 生成'

# C++ 侧的参考汇编
$refPath = Join-Path $work 'ref.s'
$refRaw = @(& $Exe --asm $driver -I $Src 2>&1 | ForEach-Object { [string]$_ })
if ($LASTEXITCODE -ne 0) {
    Write-Host 'FAIL hnxc --asm 失败'
    exit 1
}
Set-Content -LiteralPath $refPath -Value $refRaw -Encoding utf8
$ref = Read-Lines $refRaw

# 第一代自编译
$s1Path = Join-Path $work 's1.s'
$s1Raw = @(& $gen1 --asm $driver -I $Src 2>&1 | ForEach-Object { [string]$_ })
$c1 = $LASTEXITCODE
if ($c1 -ne 0) {
    Write-Host ("FAIL 第一代自编译退出码 {0}" -f $c1)
    $s1Raw | Select-Object -First 5 | ForEach-Object { Write-Host ("    " + $_) }
    exit 1
}
Set-Content -LiteralPath $s1Path -Value $s1Raw -Encoding utf8
$s1 = Read-Lines $s1Raw
if ($s1.Count -lt 1000) {
    Write-Host ("FAIL 第一代自编译只输出 {0} 行，显然没编完" -f $s1.Count)
    exit 1
}
Write-Host ("OK   第一代自编译 {0} 行" -f $s1.Count)

# 与 C++ 版逐字节
if ((First-Diff $ref $s1) -ne 0) {
    Write-Host ("FAIL 第一代汇编与 hnxc 不一致（C++ {0} 行 / 第一代 {1} 行）" -f $ref.Count, $s1.Count)
    $bad += 1
} else {
    Write-Host ("OK   第一代汇编与 hnxc --asm 逐字节一致（{0} 行）" -f $s1.Count)
}

# 组装出 SR1.exe：不再借道 g++，直接由第一代 代码.exe 走自研后端产出可执行文件
$sr1 = Join-Path $work 'SR1.exe'
$l1 = & $gen1 $driver -I $Src -o $sr1 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host ("FAIL 第一代链接失败: {0}" -f (($l1 | Select-Object -Last 3) -join ' / '))
    exit 1
}
Write-Host 'OK   SR1.exe 由 代码.exe 自研后端直接产出（未经 g++）'

# 第二代自编译，验证固定点
$s2Raw = @(& $sr1 --asm $driver -I $Src 2>&1 | ForEach-Object { [string]$_ })
$c2 = $LASTEXITCODE
if ($c2 -ne 0) {
    Write-Host ("FAIL 第二代自编译退出码 {0}" -f $c2)
    exit 1
}
$s2 = Read-Lines $s2Raw
if ((First-Diff $s1 $s2) -ne 0) {
    Write-Host ("FAIL 固定点未达成（第一代 {0} 行 / 第二代 {1} 行）" -f $s1.Count, $s2.Count)
    $bad += 1
} else {
    Write-Host ("OK   汇编固定点达成：SR1 与 SR2 产出的汇编逐字节一致（{0} 行）" -f $s2.Count)
}

# 二进制固定点：SR1 再编自己一次，SR1.exe 与 SR2.exe 必须逐字节相同
$sr2 = Join-Path $work 'SR2.exe'
$l2 = & $sr1 $driver -I $Src -o $sr2 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host ("FAIL 第二代链接失败: {0}" -f (($l2 | Select-Object -Last 3) -join ' / '))
    exit 1
}
$a = [System.IO.File]::ReadAllBytes($sr1)
$b = [System.IO.File]::ReadAllBytes($sr2)
$same = ($a.Length -eq $b.Length)
if ($same) {
    for ($i = 0; $i -lt $a.Length; $i++) {
        if ($a[$i] -ne $b[$i]) { $same = $false; break }
    }
}
if ($same) {
    Write-Host ("OK   二进制固定点达成：SR1 与 SR2 逐字节相同（{0} 字节）" -f $a.Length)
} else {
    Write-Host ("FAIL 二进制固定点未达成（SR1 {0} 字节 / SR2 {1} 字节）" -f $a.Length, $b.Length)
    $bad += 1
}

Write-Output ''
if ($bad -eq 0) {
    Write-Output ('自举成功：{0} 行汇编三代一致' -f $s1.Count)
    exit 0
}
Write-Output ('自举失败：{0} 处问题' -f $bad)
exit 1

