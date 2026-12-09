# Watch Dogs 2 天空闪烁：DXVK 应用与回滚

看门狗2 在较新的 NVIDIA 显卡（RTX 30/40/50 系）上抬头看天空时，天空和远景建筑会**整块高频闪烁**。这不是显卡坏了，是游戏自身 DX11 渲染的 bug；育碧已经停止维护，不会修。

这个仓库记录原因、修复步骤，以及两个辅助脚本：

- `回滚-DXVK.ps1`：一键删除 DXVK 相关文件，恢复原生 DX11；
- `阻止Windows更新替换显卡驱动.ps1`：阻止 Windows 更新把已装好的显卡驱动替换成旧版本。

> 本仓库**不包含 DXVK 二进制**。请从官方 release 下载，见下文。

## 基于什么 / 实现了什么

**这不是一个原创修复。** 修复方案来自 DXVK 已经内置的 Watch Dogs 2 workaround（`d3d11.forceComputeUavBarriers`）和上游 issue #4146；本仓库做的是在 Windows 版上正确应用、验证、回滚。

**基于**：DXVK 3.1.1（zlib 许可证）、Windows 的 EasyAntiCheat 启动参数、DXVK 的 `dxvk.conf` 配置。

**实现**：

- 一份可复现的安装 / 验证步骤；
- `回滚-DXVK.ps1`：安全检查 + 列清单 + 删除 DXVK 文件；
- `阻止Windows更新替换显卡驱动.ps1`：两个注册表值，阻止驱动被 Windows 更新替换；
- 把副作用（联机不可用、着色器编译顿挫）写清楚。

---

## 根因

游戏（Disrupt 引擎）提交 compute shader 时缺少必要的内存 barrier。三条独立证据：

1. DXVK 源码里内置了这款游戏的专属补丁（`src/util/config/config.cpp`）：

   ```cpp
   /* Watch Dogs 2 - ships broken compute shaders *
    * with no barriers when they are needed       */
   { R"(\\WatchDogs2\.exe$)", {{
     { "d3d11.forceComputeUavBarriers", "True" },
   }} },
   ```

2. DXVK v2.6 更新日志：`Watch Dogs 2: Worked around a game bug that would cause the sky to flicker`。
3. 上游 issue [doitsujin/dxvk#4146](https://github.com/doitsujin/dxvk/issues/4146) 被维护者标记为 **`game bug`**。

老 DX11 引擎 + 新架构显卡的兼容性问题，所以偏偏新卡中招。

---

## 修复：用 DXVK 把 DX11 转到 Vulkan

DXVK 会强制给那些 compute shader 补上 barrier，从机制上消除闪烁。

### 1. 下载 DXVK

从官方 release 下载 **v3.1.1** 的 `dxvk-3.1.1.tar.gz`：

<https://github.com/doitsujin/dxvk/releases/download/v3.1.1/dxvk-3.1.1.tar.gz>

SHA256：

```
40565B4A724AADC4433FA4E010B4B23916D9B1F1BAEEE64E17186DB94F54E608
```

### 2. 放入游戏目录

解压后，把 **x64** 目录里的 `d3d11.dll` 和 `dxgi.dll` 复制到游戏的两个目录（两个都要放）：

```
<游戏安装目录>\bin\
<游戏安装目录>\bin_plus\
```

- `bin\` 是 `EasyAntiCheat\Launcher\Settings.json` 里指定的默认启动目标；
- `bin_plus\` 是带高清材质包的另一个副本，两者的渲染核心（`Disrupt_64.dll`）是独立的。

> 只新增文件，不修改任何游戏原始文件；删掉这两个 dll 就还原。

### 3. 关掉 EAC 启动

Ubisoft Connect → 游戏 → 看门狗2 → 属性 → 添加启动参数：

```
-eac_launcher
```

原因：看门狗2 的 EasyAntiCheat 在单人离线模式下也会加载并实时监控，不关掉会拦截 DXVK。代价是**联机功能不可用**。

### 4. 关掉 DXVK 内置限帧器（可选，但强烈建议）

如果游戏帧率高于显示器刷新率，DXVK 会启用自带的软件定时器限帧器，导致画面一卡一卡。在游戏根目录新建 `dxvk.conf`：

```ini
dxgi.maxFrameRate = -1
dxvk.maxFrameRate = -1
```

`-1` 是 DXVK 文档定义的「永远关闭限帧器」。DXVK 从当前工作目录读取 `dxvk.conf`，而游戏的 CWD 就是安装根目录。

---

## 验证

启动后看游戏目录里的 `WatchDogs2_dxgi.log` / `WatchDogs2_d3d11.log`，应该出现：

```
info:  Found config file: dxvk.conf
info:  Found built-in config:
info:    d3d11.forceComputeUavBarriers = True
info:  Effective configuration:
info:    d3d11.forceComputeUavBarriers = True
info:    dxvk.maxFrameRate = -1
info:    dxgi.maxFrameRate = -1
```

同时不应再出现 `Engaging frame rate limiter` 和 `poor frame pacing`。

进新区域时第一次遇到新着色器会顿一下，属正常现象；同一区域走第二遍不会重复。

---

## 回滚

### 一键

```powershell
.\回滚-DXVK.ps1                       # 自动找游戏目录
.\回滚-DXVK.ps1 -GameRoot "D:\steam\WATCH_DOGS2"
```

脚本会先列出待删除文件（4 个 dll + `dxvk.conf` + DXVK 日志），确认游戏没在运行后再删，不碰任何游戏原始文件。

### 手动

1. 删除 `bin\` 和 `bin_plus\` 下的 `d3d11.dll`、`dxgi.dll`；
2. 删除游戏根目录的 `dxvk.conf`；
3. 去 Ubisoft Connect 删掉启动参数 `-eac_launcher`（否则联机反作弊仍是关闭状态）。

---

## 阻止 Windows 更新替换显卡驱动

Windows 更新有时会把已安装的 NVIDIA 驱动替换成更旧的版本，导致游戏启动崩溃。管理员 PowerShell 运行：

```powershell
.\阻止Windows更新替换显卡驱动.ps1
```

它只写两个注册表值：

- `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching\SearchOrderConfig = 0`
- `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\ExcludeWUDriversInQualityUpdate = 1`

正常的安全更新和功能更新不受影响。回滚方法在脚本输出末尾。

---

## 副作用与取舍

| 项目 | 影响 |
|---|---|
| 联机 | **不可用**。装 DXVK 必须关 EAC；想联机只能回滚 |
| 着色器编译 | 进新场景首次会顿一下，无法消除；同区域第二遍正常 |
| GPU 占用 | 基本跑满，属正常（游戏没做限帧优化） |
| 游戏文件 | 只新增 dll + conf，不修改原始文件，删除即还原 |

---

## 目录

```
README.md                            本文件
回滚-DXVK.ps1                       一键回滚
阻止Windows更新替换显卡驱动.ps1     阻止驱动被 Windows 更新替换
```

## 引用与第三方

- **DXVK**：© doitsujin and contributors，zlib 许可证；上游仓库 <https://github.com/doitsujin/dxvk>。
- README 引用了 DXVK `src/util/config/config.cpp` 的一小段注释，仅用于说明 workaround 来源；完整 zlib 文本与署名见 [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)。
- **Watch Dogs 2 / Ubisoft**：游戏与商标归 Ubisoft 所有；本项目与 Ubisoft 无关联，未获得其认可。
- **EasyAntiCheat**：归其各自权利人；关闭 EAC 仅用于离线单机，联机功能不可用。
- 本仓库不包含 DXVK 二进制、游戏文件或反作弊组件。

## 参考

- DXVK releases: <https://github.com/doitsujin/dxvk/releases>
- DXVK issue #4146: <https://github.com/doitsujin/dxvk/issues/4146>
- DXVK 配置文档: <https://github.com/doitsujin/dxvk/wiki/Configuration>

## License

MIT（仅限本仓库的脚本与文档；DXVK 本身使用 zlib 许可证，版权归其作者）
