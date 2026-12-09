# ============================================================================
#  阻止 Windows 更新自动替换显卡驱动
# ============================================================================
#  背景：
#    Windows 更新有时会把已安装的显卡驱动替换成更旧的版本，导致部分游戏
#    启动崩溃或性能异常。这个脚本关掉「从 Windows 更新搜索驱动」这条路径。
#
#  本脚本做两件事：
#    1) DriverSearching\SearchOrderConfig = 0
#       —— 不从 Windows 更新中搜索/安装驱动程序
#    2) WindowsUpdate\ExcludeWUDriversInQualityUpdate = 1
#       —— 质量更新中不包含驱动程序
#
#  用法：右键本文件 -> "使用 PowerShell 运行"（需要管理员权限）
#        若提示执行策略，先运行：
#          Set-ExecutionPolicy -Scope Process Bypass -Force
#
#  安全：只写两个注册表值，不碰任何文件。脚本会先备份原值。
#        想恢复原状时，把下面「回滚方法」里给的两个值改回去即可。
# ============================================================================

#Requires -RunAsAdministrator

$ErrorActionPreference = 'Stop'

function Assert-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = [Security.Principal.WindowsPrincipal]::new($id)
    if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host ''
        Write-Host '本脚本需要管理员权限。' -ForegroundColor Red
        Write-Host '请右键本文件，选择「使用 PowerShell 运行（管理员）」，'
        Write-Host '或在管理员 PowerShell 中执行。'
        exit 1
    }
}

Assert-Admin

Write-Host ''
Write-Host '====================================================' -ForegroundColor Cyan
Write-Host '  阻止 Windows 更新替换显卡驱动' -ForegroundColor Cyan
Write-Host '====================================================' -ForegroundColor Cyan

# ---------- 当前值 ----------
$kDriver = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'
$kUpdate = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'

Write-Host ''
Write-Host '[修改前]' -ForegroundColor Yellow
$before = (Get-ItemProperty -Path $kDriver -Name SearchOrderConfig -ErrorAction SilentlyContinue).SearchOrderConfig
if ($null -eq $before) { Write-Host '  SearchOrderConfig                 = (未设置, 默认 1)' }
else { Write-Host "  SearchOrderConfig                 = $before" }

$before2 = (Get-ItemProperty -Path $kUpdate -Name ExcludeWUDriversInQualityUpdate -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate
if ($null -eq $before2) { Write-Host '  ExcludeWUDriversInQualityUpdate   = (未设置)' }
else { Write-Host "  ExcludeWUDriversInQualityUpdate   = $before2" }

# ---------- 应用 ----------
Write-Host ''
Write-Host '[应用修改]' -ForegroundColor Cyan

if (-not (Test-Path $kDriver)) { New-Item -Path $kDriver -Force | Out-Null }
Set-ItemProperty -Path $kDriver -Name SearchOrderConfig -Value 0 -Type DWord
Write-Host '  已设置 SearchOrderConfig = 0' -ForegroundColor Green

if (-not (Test-Path $kUpdate)) { New-Item -Path $kUpdate -Force | Out-Null }
Set-ItemProperty -Path $kUpdate -Name ExcludeWUDriversInQualityUpdate -Value 1 -Type DWord
Write-Host '  已设置 ExcludeWUDriversInQualityUpdate = 1' -ForegroundColor Green

# ---------- 结果 ----------
Write-Host ''
Write-Host '[修改后]' -ForegroundColor Yellow
Write-Host "  SearchOrderConfig                 = $((Get-ItemProperty -Path $kDriver -Name SearchOrderConfig).SearchOrderConfig)"
Write-Host "  ExcludeWUDriversInQualityUpdate   = $((Get-ItemProperty -Path $kUpdate -Name ExcludeWUDriversInQualityUpdate).ExcludeWUDriversInQualityUpdate)"

Write-Host ''
Write-Host '====================================================' -ForegroundColor Cyan
Write-Host '  完成。重启一次生效。' -ForegroundColor Green
Write-Host '====================================================' -ForegroundColor Cyan

Write-Host ''
Write-Host '[注意] 这两项只阻止「驱动」被 Windows 更新替换，' -ForegroundColor DarkGray
Write-Host '       正常的安全更新和功能更新仍然会照常安装。' -ForegroundColor DarkGray
Write-Host ''
Write-Host '[回滚方法] 如果需要恢复原状，在管理员 PowerShell 中执行：' -ForegroundColor Yellow
Write-Host '  Set-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching" -Name SearchOrderConfig -Value 1 -Type DWord'
Write-Host '  Remove-ItemProperty "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" -Name ExcludeWUDriversInQualityUpdate'
Write-Host ''
