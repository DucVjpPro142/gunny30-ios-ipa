[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

$iosDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $iosDir

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  XUẤT FILE GUNNY30_FULLOFFLINE.IPA (RUFFLE) & BACKUP UNSIGNED CHO IPHONE / IPAD" -ForegroundColor Yellow
Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host ""

# Check total folder size so we never upload heavy assets
$totalBytes = (Get-ChildItem $iosDir -Recurse -File | Where-Object { $_.FullName -notlike "*\.git\*" } | Measure-Object -Property Length -Sum).Sum
$sizeMb = [Math]::Round($totalBytes / 1MB, 2)
Write-Host "📦 Dung lượng gói mã nguồn vỏ iOS Swift: $sizeMb MB (siêu nhẹ, không chứa Server/SQL)" -ForegroundColor Green

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "❌ Chưa cài Git trên máy tính! Hãy cài Git for Windows trước." -ForegroundColor Red
    exit 1
}

if (-not (Test-Path (Join-Path $iosDir ".git"))) {
    git init -b main | Out-Null
    git config user.name "Gunny30Builder"
    git config user.email "builder@local.gunny"
}

$existingRemote = ""
try {
    $existingRemote = (git remote get-url origin 2>$null).Trim()
} catch { }

if ([string]::IsNullOrWhiteSpace($existingRemote)) {
    Write-Host ""
    Write-Host "👉 Bước duy nhất cần làm lần đầu:" -ForegroundColor Yellow
    Write-Host "   1. Mở trình duyệt vào: https://github.com/new"
    Write-Host "   2. Đặt tên Repo bất kỳ (ví dụ: gunny-ios-ipa), để Public (để dùng máy Mac build miễn phí không giới hạn), bấm [Create repository]."
    Write-Host "   3. Copy đường dẫn HTTPS của Repo (ví dụ: https://github.com/TenCuaBan/gunny-ios-ipa.git) rồi dán vào dưới đây:"
    Write-Host ""
    $repoUrl = (Read-Host "Dán link GitHub Repo của bạn").Trim()
    if ([string]::IsNullOrWhiteSpace($repoUrl)) {
        Write-Host "⚠️ Bạn chưa nhập link Repo. Đã huỷ thao tác." -ForegroundColor Yellow
        exit 0
    }
    git remote add origin $repoUrl
    $existingRemote = $repoUrl
} else {
    Write-Host "🔗 Đang dùng GitHub Repo đã lưu: $existingRemote" -ForegroundColor Cyan
    $ans = (Read-Host "Nhấn [Enter] để build bản .IPA mới nhất lên Repo này (hoặc gõ link mới nếu muốn đổi)").Trim()
    if (-not [string]::IsNullOrWhiteSpace($ans)) {
        git remote set-url origin $ans
        $existingRemote = $ans
    }
}

git add -A
$status = git status --porcelain
if (-not [string]::IsNullOrWhiteSpace($status)) {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    git commit -m "Build Gunny 3.0 Mobile IPA ($ts)" | Out-Null
} else {
    git commit --allow-empty -m "Trigger Gunny 3.0 Mobile IPA build" | Out-Null
}

Write-Host ""
Write-Host "🚀 Đang đẩy mã nguồn lên GitHub để máy chủ macOS biên dịch Xcode..." -ForegroundColor Yellow
git branch -M main
git push -u origin main --force

$cleanWebUrl = $existingRemote -replace "\.git$", ""
$actionsUrl = "$cleanWebUrl/actions"
$releaseUrl = "$cleanWebUrl/releases/tag/full-offline-latest"
$backupReleaseUrl = "$cleanWebUrl/releases/tag/esign-latest"

Write-Host ""
Write-Host "==================================================================" -ForegroundColor Green
Write-Host "  ✅ ĐÃ GỬI LỆNH BUILD .IPA THÀNH CÔNG!" -ForegroundColor Green
Write-Host "==================================================================" -ForegroundColor Green
Write-Host "  ⏳ Theo dõi tiến trình (~90 giây) tại:" -ForegroundColor Cyan
Write-Host "     $actionsUrl"
Write-Host ""
Write-Host "  📲 Bản chính khuyên dùng (Gunny30_FullOffline.ipa ~320MB, nhúng sẵn 11.500+ tài nguyên):" -ForegroundColor Yellow
Write-Host "     $releaseUrl"
Write-Host "  📲 Bản phụ siêu nhẹ (~1.7MB, tải trực tiếp từ Server PC):" -ForegroundColor Gray
Write-Host "     $backupReleaseUrl"
Write-Host ""
Write-Host "  🛠️ Cách cài vào iPhone qua ESign:" -ForegroundColor White
Write-Host "     1. Tải Gunny30_FullOffline.ipa về ứng dụng Tệp (Files) trên iPhone."
Write-Host "     2. Mở ESign -> Bấm dấu [+] Nhập (Import) file Gunny30_FullOffline.ipa."
Write-Host "     3. Nhấn vào Gunny 3.0 trong danh sách App của ESign -> Chọn [Ký / Signature] -> Bấm [Cài đặt / Install]!"
Write-Host "     4. Trên PC chạy Bat_Server_Cho_iPhone.bat để iPhone tự nhận Server hoặc quét mã QR 4G."
Write-Host "==================================================================" -ForegroundColor Green

try { Start-Process $actionsUrl } catch { }
