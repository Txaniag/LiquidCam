param(
    [string]$ChromePath = "C:\Program Files\Google\Chrome\Application\chrome.exe"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$html = Join-Path $root "design\app-icon.html"
$output = Join-Path $root "LiquidCam\Assets.xcassets\AppIcon.appiconset\AppIcon-1024.png"

if (-not (Test-Path -LiteralPath $ChromePath)) {
    throw "Chrome was not found at: $ChromePath"
}

$uri = ([System.Uri]$html).AbsoluteUri
& $ChromePath `
    --headless=new `
    --disable-gpu `
    --hide-scrollbars `
    --force-device-scale-factor=1 `
    --window-size=1024,1024 `
    --screenshot="$output" `
    $uri | Out-Null

Start-Sleep -Milliseconds 500
Get-Item -LiteralPath $output | Select-Object FullName, Length, LastWriteTime

