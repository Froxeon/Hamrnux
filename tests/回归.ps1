param(
    [string]$Exe = "",
    [switch]$Update,
    [switch]$SkipNegative,
    [switch]$SkipBootstrap,
    [switch]$SkipSelfHost
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
if ($Exe -eq "") { $Exe = Join-Path $root "bin\hnxc.exe" }
if (-not (Test-Path $Exe)) { Write-Host "compiler not found: $Exe" -ForegroundColor Red; exit 1 }

$work = Join-Path $env:TEMP "hnxreg\reg"
New-Item -ItemType Directory -Force -Path $work > $null
$golden = Join-Path $PSScriptRoot "期望"

$libs = @("符号表.hamr", "词法库.hamr", "全局库.hamr", "语法库.hamr", "代码库.hamr", "后端库.hamr")
$drivers = @("词法.hamr", "预处理.hamr", "模块加载.hamr", "语法.hamr", "代码.hamr")

$negatives = [ordered]@{
    "bad_fullwidth.hamr"     = 1
    "bad_macro_recursive.hamr" = 1
    "bad_private.hamr"       = 1
    "bad_noimport.hamr"      = 1
    "bad_from_only.hamr"     = 1
    "bad_pointer.hamr"       = 3
    "bad_ptrtype.hamr"       = 1
    "bad_ref.hamr"           = 1
    "bad_struct.hamr"        = 4
    "bad_struct_call.hamr"   = 3
    "bad_struct_self.hamr"   = 2
    "bad_fallthrough.hamr"   = 1
    "bad_scope.hamr"         = 1
    "bad_const.hamr"         = 5
    "bad_const_init.hamr"    = 1
    "bad_lifecycle.hamr"     = 3
    "bad_ctor_name.hamr"     = 2
    "bad_member.hamr"        = 1
    "bad_heap.hamr"          = 2
    "bad_全局.hamr"          = 4
    "bad_全局私有.hamr"      = 1
    "bad_赋值.hamr"          = 1
    "bad_赋值语法.hamr"      = 5
}

$pass = 0
$fail = 0
$failList = New-Object System.Collections.ArrayList

function Report($ok, $name, $detail) {
    if ($ok) {
        Write-Host ("  ok   " + $name) -ForegroundColor DarkGray
    } else {
        Write-Host ("  FAIL " + $name + "  " + $detail) -ForegroundColor Red
        $script:failList.Add($name) > $null
    }
}

Write-Host "== positives ==" -ForegroundColor Cyan
$srcs = Get-ChildItem (Join-Path $PSScriptRoot "*.hamr") | Sort-Object Name
foreach ($f in $srcs) {
    if ($libs -contains $f.Name -or $drivers -contains $f.Name) { continue }
    if ($f.Name.StartsWith("bad_")) { continue }
    $name = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
    $outExe = Join-Path $work ($name + ".exe")
    $build = & $Exe $f.FullName -I $PSScriptRoot -I (Join-Path $PSScriptRoot "demo") -I (Join-Path $root "lib") -o $outExe 2>&1
    if ($LASTEXITCODE -ne 0) {
        $fail += 1
        Report $false $name ("build failed: " + ($build -join " / "))
        continue
    }
    Push-Location $work
    $out = & $outExe 2>&1
    $code = $LASTEXITCODE
    Pop-Location
    $text = ($out | Out-String).Replace("`r`n", "`n").TrimEnd("`n")
    $goldFile = Join-Path $golden ($name + ".txt")
    if ($Update) {
        New-Item -ItemType Directory -Force -Path $golden > $null
        Set-Content -Path $goldFile -Value $text -Encoding utf8 -NoNewline
        $okRun = ($code -eq 0)
        Report $okRun $name "exit code $code"
        if ($okRun) { $pass += 1 }
        continue
    }
    $detail = ""
    $ok = $true
    if ($code -ne 0) { $ok = $false; $detail = "exit code $code" }
    if ($ok -and (Test-Path $goldFile)) {
        $want = (Get-Content -Path $goldFile -Raw -Encoding utf8)
        if ($null -eq $want) { $want = "" }
        $want = $want.Replace("`r`n", "`n").TrimEnd("`n")
        $have = $text
        if ($want -ne $have) { $ok = $false; $detail = "output mismatch" }
    }
    if ($ok) { $pass += 1 }
    Report $ok $name $detail
}

if (-not $SkipNegative) {
    Write-Host "== negatives ==" -ForegroundColor Cyan
    foreach ($k in $negatives.Keys) {
        $path = Join-Path $PSScriptRoot $k
        if (-not (Test-Path $path)) {
            $fail += 1
            Report $false $k "missing test file"
            continue
        }
        $res = & $Exe $path -I $PSScriptRoot 2>&1
        $code = $LASTEXITCODE
        $errs = ($res | Select-String -Pattern "error:" -AllMatches).Count
        $ok = ($code -eq 1 -and $errs -eq $negatives[$k])
        if ($ok) { $pass += 1 } else { $fail += 1 }
        Report $ok $k ("exit=" + $code + " errors=" + $errs + " want=" + $negatives[$k])
    }

    Write-Host "== cycle ==" -ForegroundColor Cyan
    $res = & $Exe (Join-Path $PSScriptRoot "cycle\a.hamr") -I (Join-Path $PSScriptRoot "cycle") 2>&1
    $code = $LASTEXITCODE
    $hit = [bool]($res | Select-String -Pattern "circular import detected" -SimpleMatch)
    $ok = ($code -eq 1 -and $hit)
    if ($ok) { $pass += 1 } else { $fail += 1 }
    Report $ok "cycle" ("exit=" + $code + " circular=" + $hit)
}

if (-not $SkipBootstrap) {
    Write-Host "== bootstrap ==" -ForegroundColor Cyan
    $pairs = @(
        @{ src = "tests\词法.hamr"; exe = "词法.exe"; script = "对拍词法.ps1"; srcArg = "tests" },
        @{ src = "tests\预处理.hamr"; exe = "预处理.exe"; script = "对拍预处理.ps1"; srcArg = "tests" },
        @{ src = "tests\语法.hamr"; exe = "语法.exe"; script = "对拍语法.ps1"; srcArg = "tests" },
        @{ src = "tests\代码.hamr"; exe = "代码.exe"; script = "对拍代码.ps1"; srcArg = "tests" }
    )
    $boot = Join-Path $env:TEMP "hnxreg\boot"
    New-Item -ItemType Directory -Force -Path $boot > $null
    foreach ($p in $pairs) {
        $name = [System.IO.Path]::GetFileNameWithoutExtension($p.exe)
        $outExe = Join-Path $boot $p.exe
        $full = Join-Path $root $p.src
        if (-not (Test-Path $full)) {
            $fail += 1
            Report $false $name "missing bootstrap source"
            continue
        }
        $build = & $Exe $full -I (Join-Path $root "tests") -o $outExe 2>&1
        if ($LASTEXITCODE -ne 0) {
            $fail += 1
            Report $false $name ("build failed: " + ($build -join " / "))
            continue
        }
        $diff = & pwsh -NoProfile -File (Join-Path $PSScriptRoot $p.script) -Exe $outExe -Src (Join-Path $root $p.srcArg) 2>&1
        $code = $LASTEXITCODE
        $ok = ($code -eq 0)
        if ($ok) { $pass += 1 } else { $fail += 1 }
        $tail = ($diff | Select-Object -Last 2) -join " / "
        Report $ok $name ($tail)
    }
}

if (-not $SkipSelfHost) {
    Write-Host "== self-host ==" -ForegroundColor Cyan
    $sh = & pwsh -NoProfile -File (Join-Path $PSScriptRoot "自举.ps1") -Exe $Exe -Src $PSScriptRoot 2>&1
    $code = $LASTEXITCODE
    $ok = ($code -eq 0)
    if ($ok) { $pass += 1 } else { $fail += 1 }
    $tail = ($sh | Select-Object -Last 1) -join " / "
    Report $ok "自举" $tail
}

if (-not $SkipBootstrap) {
    Write-Host "== driver ==" -ForegroundColor Cyan
    $drvExe = Join-Path $env:TEMP "hnxreg\boot\代码.exe"
    if (Test-Path $drvExe) {
        $drvDir = Join-Path $env:TEMP "hnxreg\drv"
        New-Item -ItemType Directory -Force -Path $drvDir > $null
        $drvOut = Join-Path $drvDir "hello_self.exe"
        $b = & $drvExe (Join-Path $PSScriptRoot "hello.hamr") -I $PSScriptRoot -o $drvOut 2>&1
        $ok = ($LASTEXITCODE -eq 0 -and (Test-Path $drvOut))
        $text = ""
        if ($ok) {
            Push-Location $drvDir
            $text = ((& $drvOut 2>&1 | Out-String).Replace("`r`n", "`n")).TrimEnd("`n")
            $rc = $LASTEXITCODE
            Pop-Location
            $ok = ($rc -eq 0)
            $want = (Get-Content (Join-Path $golden "hello.txt") -Raw -Encoding utf8)
            if ($null -eq $want) { $want = "" }
            $want = $want.Replace("`r`n", "`n").TrimEnd("`n")
            if ($ok -and $want -ne $text) { $ok = $false }
        }
        if ($ok) { $pass += 1 } else { $fail += 1 }
        Report $ok "自举版驱动链接" (($b | Select-Object -Last 1) -join " / ")
    }
}

if (-not $SkipBootstrap) {
    Write-Host "== diagnostics ==" -ForegroundColor Cyan
    $diagExe = Join-Path $env:TEMP "hnxreg\boot\代码.exe"
    if (Test-Path $diagExe) {
        $dr = & pwsh -NoProfile -File (Join-Path $PSScriptRoot "对拍诊断.ps1") -Exe $diagExe -Src $PSScriptRoot 2>&1
        $code = $LASTEXITCODE
        $ok = ($code -eq 0)
        if ($ok) { $pass += 1 } else { $fail += 1 }
        $tail = ($dr | Select-Object -Last 1) -join " / "
        Report $ok "诊断对拍" $tail
    }
}

Write-Host "== module loader ==" -ForegroundColor Cyan
$mlSrc = Join-Path $PSScriptRoot "模块加载.hamr"
$mlExe = Join-Path $env:TEMP "hnxreg\boot\模块加载.exe"
if (Test-Path $mlSrc) {
    $bootDir = Split-Path -Parent $mlExe
    New-Item -ItemType Directory -Force -Path $bootDir > $null
    $b = & $Exe $mlSrc -I $PSScriptRoot -o $mlExe 2>&1
    if ($LASTEXITCODE -ne 0) {
        $fail += 1
        Report $false "模块加载" ("build failed: " + ($b -join " / "))
    } else {
        $cases = [ordered]@{
            "tests\chain\甲.hamr|tests\chain"     = "加载 甲  tests/chain/甲.hamr`n加载 乙  tests/chain/乙.hamr`n加载 丁  tests/chain/丁.hamr`n加载 丙  tests/chain/丙.hamr`n模块数 4"
            "tests\chain\自环.hamr|tests\chain"   = "加载 自环  tests/chain/自环.hamr`nerror: circular import detected: 自环.hamr → 自环.hamr`n模块数 1"
            "tests\cycle\a.hamr|tests\cycle"      = "加载 a  tests/cycle/a.hamr`n加载 b  tests/cycle/b.hamr`nerror: circular import detected: a.hamr → b.hamr → a.hamr`n模块数 2"
            "tests\结构体跨模块.hamr|tests"       = "加载 结构体跨模块  tests/结构体跨模块.hamr`n加载 坐标  tests/demo/坐标.hamr`n模块数 2"
            "tests\模块导入.hamr|tests"           = "加载 模块导入  tests/模块导入.hamr`n加载 工具  tests/demo/工具.hamr`n模块数 2"
        }
        Push-Location $root
        foreach ($k in $cases.Keys) {
            $parts = $k.Split("|")
            $out = & $mlExe $parts[0] -I $parts[1] 2>&1
            $text = (($out | Out-String).Replace("`r`n", "`n")).TrimEnd("`n")
            $ok = ($text -eq $cases[$k])
            if ($ok) { $pass += 1 } else { $fail += 1 }
            Report $ok ("模块加载 " + $parts[0]) $text
        }
        Pop-Location
    }
}

Write-Host "== ast dump ==" -ForegroundColor Cyan
$astFiles = 0
$once = @{}
foreach ($f in (Get-ChildItem (Join-Path $PSScriptRoot "*.hamr") | Sort-Object Name)) {
    $one = & $Exe --ast $f.FullName -I $PSScriptRoot -I (Join-Path $PSScriptRoot "demo") 2>&1
    if ($LASTEXITCODE -ne 0) { continue }
    if (($one.Count -ge 2) -and ($one[0] -like "(program entry *")) {
        $astFiles += 1
        $once[$f.Name] = ($one -join "`n")
    } else {
        $fail += 1
        Report $false ("ast " + $f.Name) "malformed dump"
    }
}
$repeat = @("hello.hamr", "raii.hamr", "loop.hamr", "switch.hamr", "模块加载.hamr")
foreach ($n in $repeat) {
    if (-not $once.ContainsKey($n)) { continue }
    $two = & $Exe --ast (Join-Path $PSScriptRoot $n) -I $PSScriptRoot -I (Join-Path $PSScriptRoot "demo") 2>&1
    if ((($two -join "`n")) -ne $once[$n]) {
        $fail += 1
        Report $false ("ast " + $n) "not deterministic"
    }
}
if ($astFiles -ge 20) { $pass += 1 }
Report ($astFiles -ge 20) "ast dump" ("$astFiles 个文件可解析，$($repeat.Count) 个抽查两次一致")

Write-Host ""
if ($fail -eq 0) {
    Write-Host ("all passed: " + $pass) -ForegroundColor Green
    exit 0
}
Write-Host ("passed " + $pass + ", failed " + $fail + ": " + ($failList -join ", ")) -ForegroundColor Red
exit 1
