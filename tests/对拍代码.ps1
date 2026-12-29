param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Src,
    [string]$Files = 'hello,fib,loop,scope,macro,fallthrough,switch,string,fileio,struct,pointer,heap,参数,内建,下标,sret,指针链,const,模块导入,结构体跨模块,raii,member,copy,全局,跨模块全局,全局方法,symtab,macro_param,string_cmp,生命周期堆,库_向量,库_栈,库_字符串,库_映射,库_队列,库_链表,结构体引用,const方法,构造重载,构造类型重载,初始化列表,堆构造,拷贝构造,自定义赋值,移动语义,多级指针,泛型',
    [switch]$Freeze,
    [string]$Baseline = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($Baseline -eq "") { $Baseline = Join-Path $PSScriptRoot "期望\基线\代码" }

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

function Compare-One([string]$name) {
    $file = Join-Path $Src ($name + '.hamr')
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host ("FAIL {0}  找不到文件" -f $name)
        return -1
    }
    $raw = @(& $Exe --asm $file -I $Src -I "$Src\demo" -I "$root\lib" 2>&1 | ForEach-Object { [string]$_ })
    $exit = $LASTEXITCODE
    $mine = Read-Lines $raw
    $bl = Join-Path $Baseline ($name + '.txt')

    if ($Freeze) {
        if ($exit -ne 0) {
            Write-Host ("FREEZE {0}  跳过（exit={1}）" -f $name, $exit)
            return -1
        }
        New-Item -ItemType Directory -Force -Path $Baseline > $null
        Set-Content -LiteralPath $bl -Value $mine -Encoding utf8
        Write-Host ("FREEZE {0}  {1} 行" -f $name, $mine.Count)
        return $mine.Count
    }

    if (-not (Test-Path -LiteralPath $bl)) {
        Write-Host ("FAIL {0}  缺少基线 {1}" -f $name, $bl)
        return -1
    }
    if ($exit -ne 0) {
        Write-Host ("FAIL {0}  hamr 侧退出码 {1}" -f $name, $exit)
        foreach ($l in $mine) { Write-Host ("    " + $l) }
        return -1
    }
    $want = Read-Lines @(Get-Content -LiteralPath $bl -Encoding utf8)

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

$names = @($Files -split '[,;]') | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }
$total = 0
$bad = 0
foreach ($n in $names) {
    $r = Compare-One $n
    if ($r -lt 0) { $bad += 1 } else { $total += $r }
}
Write-Output ""
Write-Output ("合计 {0} 个文件、{1} 行汇编一致，{2} 个文件不一致" -f @($names).Count, $total, $bad)
if ($bad -gt 0) { exit 1 }
