param(
    [string]$Version = "27",
    [string]$Out = "dist"
)

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

Write-Output "1/4 building hnxc (self-hosted)..."

if (-not (Test-Path -LiteralPath "bin/hnxc.exe")) {
    throw "missing bin/hnxc.exe (bootstrap seed)"
}

$new = "bin/hnxc.new.exe"
if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Force }

& "bin/hnxc.exe" "tests/代码.hamr" -I tests -I lib -o $new
if ($LASTEXITCODE -ne 0) { throw "build failed" }
if (-not (Test-Path -LiteralPath $new)) { throw "build produced nothing" }

Move-Item -LiteralPath $new -Destination "bin/hnxc.exe" -Force

Write-Output "2/4 staging (Hamrnux$Version)..."

$stage = Join-Path $Out "Hamrnux$Version"
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
foreach ($d in @("bin", "lib", "examples")) {
    New-Item -ItemType Directory -Force -Path (Join-Path $stage $d) | Out-Null
}

Copy-Item -LiteralPath "bin/hnxc.exe" -Destination (Join-Path $stage "bin/hnxc.exe") -Force
Copy-Item -Path "lib/*.hamr" -Destination (Join-Path $stage "lib") -Force
Copy-Item -Path "examples/*.hamr" -Destination (Join-Path $stage "examples") -Force
Copy-Item -LiteralPath "examples/README.md" -Destination (Join-Path $stage "examples/README.md") -Force

foreach ($doc in @("README.md", "语言规范.md", "CHANGELOG.md", "LICENSE", "发布说明.md")) {
    if (Test-Path -LiteralPath $doc) {
        Copy-Item -LiteralPath $doc -Destination (Join-Path $stage $doc) -Force
    }
}

$wrapper = @'
@echo off
setlocal
"%~dp0bin\hnxc.exe" %*
'@
Set-Content -LiteralPath (Join-Path $stage "hnxc.cmd") -Value $wrapper -Encoding ascii

Write-Output "3/4 packing..."

$zip = Join-Path $Out "Hamrnux$Version.zip"
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$stamp = [DateTimeOffset]::new([datetime]::new(2020, 1, 1, 0, 0, 0, [DateTimeKind]::Unspecified))
$base = (Resolve-Path -LiteralPath $stage).Path
$entries = Get-ChildItem -LiteralPath $stage -Recurse -File |
    Sort-Object { $_.FullName.Substring($base.Length + 1) }

$fs = [System.IO.File]::Open($zip, [System.IO.FileMode]::Create)
$za = New-Object System.IO.Compression.ZipArchive($fs, [System.IO.Compression.ZipArchiveMode]::Create)
foreach ($f in $entries) {
    $rel = $f.FullName.Substring($base.Length + 1).Replace('\', '/')
    $entry = $za.CreateEntry($rel, [System.IO.Compression.CompressionLevel]::Optimal)
    $entry.LastWriteTime = $stamp
    $in = $entry.Open()
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    $in.Write($bytes, 0, $bytes.Length)
    $in.Dispose()
}
$za.Dispose()
$fs.Dispose()

Write-Output "4/4 checking layout..."

$files = Get-ChildItem -LiteralPath $stage -Recurse -File
$size = ($files | Measure-Object Length -Sum).Sum
foreach ($need in @("bin/hnxc.exe", "hnxc.cmd", "lib/向量.hamr", "examples/Hello.hamr", "README.md", "语言规范.md", "CHANGELOG.md", "LICENSE")) {
    if (-not (Test-Path -LiteralPath (Join-Path $stage $need))) { throw "missing $need in package" }
}
if (Test-Path -LiteralPath (Join-Path $stage "tests")) { throw "package must not carry tests" }

Write-Output "done."
Write-Output ("  {0}  ({1} files, {2:N1} MB) -> {3} ({4:N1} KB)" -f $stage, $files.Count, ($size / 1MB), $zip, ((Get-Item -LiteralPath $zip).Length / 1KB))
Write-Output ("  hnxc    : {0}" -f (& (Join-Path $stage "bin/hnxc.exe") --version))
