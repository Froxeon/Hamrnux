param(
    [switch]$Publish,
    [string]$Repo = "Froxeon/Hamrnux",
    [string]$Tag = "v27.0.0"
)

$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)

function Step($text) {
    Write-Host ""
    Write-Host "== $text" -ForegroundColor Cyan
}

Step "1/6 检查工作区"
$dirty = git status --porcelain
if ($dirty) { throw "工作区不干净，先提交：`n$dirty" }
$head = (git rev-parse HEAD).Trim()
Write-Host "HEAD = $head"

Step "2/6 打包"
& pwsh -NoProfile -File "打包.ps1"
if ($LASTEXITCODE -ne 0) { throw "打包失败" }
$zip = "dist\Hamrnux27.zip"
$sha = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
$size = (Get-Item $zip).Length
Write-Host ("包 = {0} 字节 / SHA256 = {1}" -f $size, $sha)

Step "3/6 上传资产"
gh release upload $Tag $zip --repo $Repo --clobber
if ($LASTEXITCODE -ne 0) { throw "上传失败" }
$view = gh release view $Tag --repo $Repo --json assets | ConvertFrom-Json
$asset = $view.assets | Where-Object { $_.name -eq "Hamrnux27.zip" }
if ($null -eq $asset) { throw "远端找不到 Hamrnux27.zip" }
if ($asset.digest -ne "sha256:$sha") { throw "digest 不一致：$($asset.digest)" }
Write-Host ("远端资产 = {0} 字节，digest 一致" -f $asset.size)

Step "4/6 把 tag 移到定稿提交"
git tag -f $Tag $head
git push origin "refs/tags/$Tag" --force
if ($LASTEXITCODE -ne 0) { throw "tag 推送失败" }
Write-Host "$Tag -> $head"

Step "5/6 发布"
if (-not $Publish) {
    Write-Host "预演完成，Release 仍是 Draft。" -ForegroundColor Yellow
    Write-Host "确认无误后执行：pwsh -NoProfile -File 发布27.ps1 -Publish" -ForegroundColor Yellow
    return
}
gh release edit $Tag --repo $Repo --draft=false
if ($LASTEXITCODE -ne 0) { throw "发布失败" }

Step "6/6 发布后校验"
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
