# ============================================================
#  看门狗2 DXVK 修复 —— 一键完整回滚
# ============================================================
#  作用：删除为修复「天空/材质闪烁」而装入的全部 DXVK 相关内容，
#        让游戏恢复原生 DirectX 11 渲染。
#
#  用法：右键本文件 -> 使用 PowerShell 运行
#        （若提示执行策略限制，可先执行：
#          Set-ExecutionPolicy -Scope Process Bypass -Force ）
#
#  安全：只删除下面「待删除清单」里明确列出的文件，不触碰任何游戏原始文件。
#        脚本会先把每一项及其大小打印出来，再执行删除。
# ============================================================

[CmdletBinding()]
param(
    # 看门狗2 安装目录（包含 bin\WatchDogs2.exe 的那一层）
    [string] $GameRoot = ''
)

$ErrorActionPreference = 'Stop'

function Find-GameRoot {
    $candidates = @(
        'D:\steam\WATCH_DOGS2',
        'C:\Program Files (x86)\Steam\steamapps\common\Watch_Dogs 2',
        'D:\SteamLibrary\steamapps\common\Watch_Dogs 2',
        'E:\SteamLibrary\steamapps\common\Watch_Dogs 2',
        'C:\Program Files\Ubisoft\Ubisoft Game Launcher\games\Watch Dogs 2'
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $c 'bin\WatchDogs2.exe')) { return $c }
    }
    return ''
}

$root = $GameRoot
if (-not $root) { $root = Find-GameRoot }
if (-not $root) {
    Write-Host ''
    Write-Host '找不到看门狗2 安装目录。请用 -GameRoot 指定，例如：' -ForegroundColor Red
    Write-Host '  .\回滚-DXVK.ps1 -GameRoot "D:\steam\WATCH_DOGS2"' -ForegroundColor Yellow
    exit 1
}

$binDirs = @("$root\bin", "$root\bin_plus")
$dlls    = @('d3d11.dll', 'dxgi.dll')

Write-Host ''
Write-Host '====================================================' -ForegroundColor Cyan
Write-Host '  看门狗2 DXVK 回滚' -ForegroundColor Cyan
Write-Host '====================================================' -ForegroundColor Cyan

# ---------- 安全检查 1：游戏不能处于运行中 ----------
$running = Get-Process -Name 'WatchDogs2' -ErrorAction SilentlyContinue
if ($running) {
    Write-Host ''
    Write-Host '检测到 看门狗2 正在运行！' -ForegroundColor Red
    Write-Host '请先完全退出游戏（含任务栏托盘里的 Ubisoft Connect 启动的进程）再执行回滚。'
    exit 1
}

# ---------- 安全检查 2：确认目标确实是本游戏目录 ----------
if (-not (Test-Path "$root\bin\WatchDogs2.exe")) {
    Write-Host ''
    Write-Host "未在 $root\bin\ 找到 WatchDogs2.exe" -ForegroundColor Red
    Write-Host '目标路径不像看门狗2 安装目录，已中止以防误删。'
    exit 1
}

# ---------- 逐项列出待删清单 ----------
Write-Host ''
Write-Host '[待删除清单]' -ForegroundColor Yellow

$plan = @()
foreach ($dir in $binDirs) {
    foreach ($dll in $dlls) {
        $plan += (Join-Path $dir $dll)
    }
}
$plan += "$root\dxvk.conf"
$plan += "$root\WatchDogs2_dxgi.log"
$plan += "$root\WatchDogs2_d3d11.log"
$plan += "$root\WatchDogs2_dxgi.log.vsync-on-test"
$plan += "$root\WatchDogs2_d3d11.log.vsync-on-test"

$found = 0
foreach ($p in $plan) {
    if (Test-Path $p) {
        $size = (Get-Item $p).Length
        Write-Host ("  [有] {0,10:N0} B   {1}" -f $size, $p) -ForegroundColor White
        $found++
    }
    else {
        Write-Host ("  [无] {0,13}   {1}" -f '-', $p) -ForegroundColor DarkGray
    }
}

if ($found -eq 0) {
    Write-Host ''
    Write-Host '没有发现任何需要删除的文件——看起来已经是回滚状态。' -ForegroundColor Green
    exit 0
}

# ---------- 执行删除 ----------
Write-Host ''
Write-Host "[执行] 共 $found 个文件待删除..." -ForegroundColor Cyan

$removed = 0
foreach ($p in $plan) {
    if (Test-Path $p) {
        try {
            Remove-Item $p -Force
            Write-Host "  已删除  $p" -ForegroundColor Green
            $removed++
        }
        catch {
            Write-Host "  删除失败  $p  ->  $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

Write-Host ''
Write-Host '====================================================' -ForegroundColor Cyan
Write-Host "  回滚完成，共删除 $removed 个文件。" -ForegroundColor Green
Write-Host '====================================================' -ForegroundColor Cyan

# ---------- 仍需手动完成的事 ----------
Write-Host ''
Write-Host '[还需要手动做 1 件事]' -ForegroundColor Yellow
Write-Host ''
Write-Host '  删除启动参数 -eac_launcher' -ForegroundColor Yellow
Write-Host '    否则联机反作弊仍是关闭状态，联机功能无法使用。'
Write-Host '    路径：Ubisoft Connect -> 游戏 -> 看门狗2 -> 属性 -> 添加启动参数 -> 清空'
Write-Host ''
Write-Host '游戏画质配置无需还原：VSync=0、MultithreadedRenderEnabled=1 已是游戏原本设定。' -ForegroundColor DarkGray
Write-Host '如果之前手动改过，备份一般在 Documents\My Games\Watch_Dogs 2\ 下。' -ForegroundColor DarkGray
Write-Host ''
Write-Host '注意：回滚后天空闪烁会复发——这是游戏自身的 DX11 缺陷，育碧已不再维护。' -ForegroundColor DarkGray
Write-Host '完整说明见：看门狗2修复说明.md' -ForegroundColor DarkGray
Write-Host ''
