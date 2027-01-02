param(
    [switch]$Publish,
    [switch]$SkipSite,
    [string]$Repo = "Froxeon/Hamrnux",
    [string]$Tag = "v27.0.0",
    [string]$Site = "H:\Programming\Projects\Websites\Hamrnux"
)

$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)

function Step($text) {
    Write-Host ""
    Write-Host "== $text" -ForegroundColor Cyan
}

Step "1/7 检查工作区"
$dirty = git status --porcelain
if ($dirty) { throw "工作区不干净，先提交：`n$dirty" }
$head = (git rev-parse HEAD).Trim()
Write-Host "HEAD = $head"

Step "2/7 打包"
& pwsh -NoProfile -File "打包.ps1"
if ($LASTEXITCODE -ne 0) { throw "打包失败" }
$zip = "dist\Hamrnux27.zip"
$sha = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
$size = (Get-Item $zip).Length
$kb = [int][math]::Round($size / 1KB)
Write-Host ("包 = {0} 字节 / {1} KB / SHA256 = {2}" -f $size, $kb, $sha)

Step "3/7 同步网站"
if ($SkipSite) {
    Write-Host "已跳过（-SkipSite）"
} elseif (-not (Test-Path -LiteralPath $Site)) {
    Write-Host "找不到网站目录，跳过：$Site" -ForegroundColor Yellow
} else {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $changed = 0
    foreach ($f in (Get-ChildItem -LiteralPath $Site -Recurse -Include "*.html", "*.js", "*.md" -File)) {
        $text = [System.IO.File]::ReadAllText($f.FullName)
        $new = [regex]::Replace($text, "[0-9a-fA-F]{64}", $sha)
        $new = [regex]::Replace($new, "\d+(?=\s*KB)", "$kb")
        if ($new -ne $text) {
            [System.IO.File]::WriteAllText($f.FullName, $new, $utf8)
            Write-Host ("  同步 {0}" -f $f.FullName.Substring($Site.Length + 1))
            $changed++
        }
    }
    Write-Host ("改动文件 {0} 个" -f $changed)

    if (Test-Path -LiteralPath (Join-Path $Site "tools\check-html.js")) {
        Push-Location $Site
        try {
            node --check "js\versions.js"
            node --check "js\i18n.js"
            $r1 = node "tools\check-html.js" "."
            if ($LASTEXITCODE -ne 0) { throw "站点 HTML 自检失败：$r1" }
            $r2 = node "tools\check-i18n.js" "."
            if ($LASTEXITCODE -ne 0) { throw "站点 i18n 自检失败：$r2" }
            Write-Host ("  {0} / {1}" -f ($r1 -join " "), ($r2 -join " "))
            $ver = Get-Content "js\versions.js" -Raw
            if ($ver -notmatch [regex]::Escape($sha)) { throw "versions.js 未写入新 SHA256" }
            if ($ver -notmatch ("assetSize:\s*`"" + $kb + " KB`"")) { throw "versions.js 体积未同步" }
            Write-Host "  站点数值与包的 SHA256/体积一致"
        } finally {
            Pop-Location
        }
    }
}

Step "4/7 上传资产"
gh release upload $Tag $zip --repo $Repo --clobber
if ($LASTEXITCODE -ne 0) { throw "上传失败" }
$view = gh release view $Tag --repo $Repo --json assets | ConvertFrom-Json
$asset = $view.assets | Where-Object { $_.name -eq "Hamrnux27.zip" }
if ($null -eq $asset) { throw "远端找不到 Hamrnux27.zip" }
if ($asset.digest -ne "sha256:$sha") { throw "digest 不一致：$($asset.digest)" }
Write-Host ("远端资产 = {0} 字节，digest 一致" -f $asset.size)

Step "5/7 把 tag 移到定稿提交"
git tag -f $Tag $head
git push origin "refs/tags/$Tag" --force
if ($LASTEXITCODE -ne 0) { throw "tag 推送失败" }
Write-Host "$Tag -> $head"

Step "6/7 发布"
if (-not $Publish) {
    Write-Host "预演完成，Release 仍是 Draft。" -ForegroundColor Yellow
    Write-Host "确认无误后执行：pwsh -NoProfile -File 发布27.ps1 -Publish" -ForegroundColor Yellow
    return
}
gh release edit $Tag --repo $Repo --draft=false
if ($LASTEXITCODE -ne 0) { throw "发布失败" }

Step "7/7 发布后校验"
$r = gh release view $Tag --repo $Repo --json isDraft,assets,tagName,url | ConvertFrom-Json
if ($r.isDraft) { throw "仍是 Draft" }
$url = "https://github.com/$Repo/releases/download/$Tag/Hamrnux27.zip"
try {
    $resp = Invoke-WebRequest -Uri $url -Method Head -MaximumRedirection 5 -TimeoutSec 60
    Write-Host ("资产可下载：{0} ({1})" -f $url, $resp.StatusCode)
} catch {
    Write-Host ("资产 HEAD 探测失败，请手动打开：{0}" -f $url) -ForegroundColor Yellow
}
Write-Host ""
Write-Host "Hamrnux 27 已发布：$($r.url)" -ForegroundColor Green
