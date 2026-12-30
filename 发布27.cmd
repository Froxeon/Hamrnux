@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"

echo.
echo   Hamrnux 27 发布
echo   ----------------------------------------
echo   直接回车  = 预演（打包 + 上传资产 + 移动 tag，Release 仍是 Draft）
echo   输入 YES  = 并正式公开 Release
echo.

set "ANS="
set /p ANS=请输入：
echo.

if /i "%ANS%"=="YES" goto publish

pwsh -NoProfile -File "发布27.ps1"
set "RC=%ERRORLEVEL%"
echo.
echo   预演结束，返回码 %RC%
pause
exit /b %RC%

:publish
echo   确认公开 Hamrnux 27 吗？这会立刻对所有人可见。
set "SURE="
set /p SURE=再输入一次 YES 确认：
if /i not "%SURE%"=="YES" (
    echo   已取消。
    pause
    exit /b 1
)

pwsh -NoProfile -File "发布27.ps1" -Publish
set "RC=%ERRORLEVEL%"
echo.
echo   发布结束，返回码 %RC%
pause
exit /b %RC%
