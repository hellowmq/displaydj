<div align="center">

# DisplayDJ

**调亮度、切换模式，或不用拔线就让显示器从 Mac 桌面中下线。**

面向日常控制与自动化的 macOS 菜单栏 App 和独立命令行工具。

[English](README.md) | **简体中文**

[![macOS checks](https://github.com/hellowmq/displaydj/actions/workflows/ci.yml/badge.svg?branch=master)](https://github.com/hellowmq/displaydj/actions/workflows/ci.yml)

`macOS 13+ target` · `Swift 6` · `Apple Silicon DDC/CI` · `MIT`

[下载完整版 1.2.1](https://github.com/hellowmq/displaydj/releases/tag/v1.2.1) · [Lite 0.3.1 预发布](https://github.com/hellowmq/displaydj/releases/tag/lite-v0.3.1) · [快速开始](#快速开始) · [CLI / HTTP 参考](docs/API.md)

</div>

## 两种交付形态

| 产品 | 范围 | 状态 |
| --- | --- | --- |
| **DisplayDJ 完整版** | 亮度、显示设置、连接控制、CLI 与可选本地服务 | [下载 1.2.1](https://github.com/hellowmq/displaydj/releases/tag/v1.2.1) |
| **DisplayDJ Lite** | 内建屏亮度、支持的外屏 DDC 亮度，以及外屏断开、重新连接和恢复记录 | [下载 0.3.1 预发布版](https://github.com/hellowmq/displaydj/releases/tag/lite-v0.3.1) · [验证记录](docs/DISPLAYDJ-LITE.md) |

基础亮度和显示器连接选 Lite；显示设置、自动化和 CLI 选完整版。两者 App 身份、恢复数据和版本独立。参见[维护与发布标准](docs/MAINTENANCE.md)、[贡献说明](CONTRIBUTING.md)和[交互一致性契约](docs/INTERACTION-CONTRACT.md)。

| DisplayDJ Full | DisplayDJ Lite |
| :---: | :---: |
| <img src="Assets/Previews/DisplayDJ-1.0.2-2026-10-25.jpg" alt="Full 1.0.2：真实内建屏亮度界面" width="320"> | <img src="Assets/Previews/DisplayDJLite-0.1.0-2026-10-25.jpg" alt="Lite 0.1.0：真实内建屏亮度与未接入历史记录" width="320"> |
| [ZIP](https://github.com/hellowmq/displaydj/releases/download/v1.2.1/displaydj-1.2.1-macos-arm64.zip) · [DMG](https://github.com/hellowmq/displaydj/releases/download/v1.2.1/displaydj-1.2.1-macos-arm64.dmg) · [ZIP SHA-256](https://github.com/hellowmq/displaydj/releases/download/v1.2.1/displaydj-1.2.1-macos-arm64.zip.sha256) · [DMG SHA-256](https://github.com/hellowmq/displaydj/releases/download/v1.2.1/displaydj-1.2.1-macos-arm64.dmg.sha256) | [ZIP](https://github.com/hellowmq/displaydj/releases/download/lite-v0.3.1/displaydj-lite-0.3.1-macos-arm64.zip) · [DMG](https://github.com/hellowmq/displaydj/releases/download/lite-v0.3.1/displaydj-lite-0.3.1-macos-arm64.dmg) · [ZIP SHA-256](https://github.com/hellowmq/displaydj/releases/download/lite-v0.3.1/displaydj-lite-0.3.1-macos-arm64.zip.sha256) · [DMG SHA-256](https://github.com/hellowmq/displaydj/releases/download/lite-v0.3.1/displaydj-lite-0.3.1-macos-arm64.dmg.sha256) |

2026-10-25 的真实应用截图（Full 1.0.2 与 Lite 0.1.0）。截图展示本机内建屏；保存的 HP 未接入记录不表示设备在线，也不证明外屏 DDC 支持。

**2026-12-02：Full 1.2.1／Lite 0.3.1 预发布。** Full 确认外屏恢复后，会清理 Lite 中该屏的待恢复记录。首次恢复超时后若外屏随后上线，重试也会清理对应记录。

**2026-11-06：Full 1.2.0／Lite 0.3.0 预发布。** 两款应用都可在应用内检查更新。更新器先校验下载包并暂存新版，退出后再替换；如果 macOS 拒绝启动新版，会尝试恢复旧版。此前版本需手动升级，见[验证与限制](docs/RELEASE-2026-11-06.md)。

**2026-10-29：Full 1.1.0 / Lite 0.2.0 预发布。** 修复 DDC 查询校验，增加默认脱敏的本地诊断导出，改进唤醒、拓扑变化及连接恢复协调。两版已安装 App 均完成 H27T22S 真实亮度调节与恢复。[发布验证与限制](docs/RELEASE-2026-10-29.md)。

Lite 正常退出须先确认当前目标恢复；断开前会确认恢复子进程已就绪，用于主界面异常结束后的恢复。Dell 的普通重连、恢复退出及强制结束恢复已通过实机核验；旧 HP 未接入记录仍保留。覆盖安装不会删除恢复记录，卸载前请先恢复并退出，见[恢复与卸载说明](docs/LITE-RECOVERY.md)。

DisplayDJ 把“连接状态”也变成显示器控制的一部分，而不只是让你去拔线。主动断开一台显示器后，它会从 macOS 桌面布局中消失，窗口移到仍在线的屏幕；需要时再从菜单栏或 `display-cli` 重新连接。这不同于把屏幕调暗或发送 DDC 休眠命令。

完整版还可以控制对比度、显示器音量、显示模式和命名亮度预设。独立 CLI 无需打开 App 或常驻服务即可工作；只有需要持续状态的自动化任务才需要可选的本地 HTTP 服务。

<p align="center">
  <img src="Assets/DisplayDJIcon.svg" alt="DisplayDJ 图标" width="160">
</p>

## 为什么选择 DisplayDJ

- **不用拔线也能断开显示器**：让单台显示器退出 macOS 桌面，需要时再重新连接。DisplayDJ 会保存目标、核验拓扑变化，并拒绝可能影响多台屏幕、镜像组或最后一块在线屏幕的危险请求。
- **不只调亮度**：内建屏使用原生背光控制；支持的外屏可通过 DDC 调节亮度、对比度与音量；另有明确启用的逐屏 Gamma、显示模式、亮度预设、快捷键和可选的同百分点亮度同步。
- **按场景选择入口**：日常使用菜单栏，脚本直接运行 `display-cli`；只有需要持续状态时，才启动受令牌保护、仅监听本机 loopback 的 HTTP 服务。
- **每次写入都可验证**：DDC 操作使用稳定显示器身份、写前基线、独立回读、失败恢复与跨进程锁，不把“已请求的值”当成成功结果。

主动断开依赖 macOS 私有 API，也会受到系统与硬件环境影响。DisplayDJ 只在系统存在所需入口时提供操作；实测范围见[兼容范围](#兼容范围)。

## 使用方式

| 入口 | 适合谁 | 已实现能力 |
| --- | --- | --- |
| **DisplayDJLite.app** | 基础亮度与显示器连接 | 内建屏原生亮度、支持的外屏 DDC 亮度、逐屏反馈、断开/重连与恢复后退出；无 CLI 或本地服务 |
| **DisplayDJ.app** | 日常桌面操作 | 亮度卡片、滚轮、可选快捷键与亮度媒体键、逐屏亮度提示、别名与排序、断开/重连；显示设置窗口提供每屏 Gamma、模式、外屏音量/对比度、亮度预设与可选硬件亮度同步 |
| **display-cli** | 终端、脚本、编程 Agent | 显示器发现、亮度、恢复、断开/重连、保活、任务阶段、诊断、服务管理；无需启动 App 或后台服务 |
| **可选本地服务** | 需要 HTTP 接入或跨命令持续状态的自动化 | Bearer token 鉴权、Gamma、保活租约、会话与心跳；通过 CLI 启停 |

另保留 `displaydj` 兼容命令，原有 `get brightness` / `set brightness` 脚本可以继续使用。它保留旧 JSON schema 与退出码，不与新 CLI 的契约混用。

## 快速开始

### 下载 App

只需基础亮度和显示器连接，可下载 [Lite 0.3.1](https://github.com/hellowmq/displaydj/releases/tag/lite-v0.3.1)，将 `DisplayDJLite.app` 放入 `/Applications`。Lite 仍为预发布版。覆盖任一应用前，先恢复当前外屏并正常退出；两款 App 分别安装。

从 [完整版 1.2.1](https://github.com/hellowmq/displaydj/releases/tag/v1.2.1) 下载 arm64 ZIP 或 DMG。安装包同时包含 `DisplayDJ.app`、独立的 `display-cli` 和兼容旧脚本的 `displaydj` 命令。

当前下载包仅支持 Apple Silicon，采用 ad-hoc 签名，尚未经过 Developer ID 签名和 Apple 公证，因此 macOS 可能阻止首次启动。可在 Finder 中按住 Control 点击 DisplayDJ 并选择“打开”，或前往“系统设置 → 隐私与安全性”允许打开。全局快捷键和可选亮度媒体键需要辅助功能权限。覆盖 ad-hoc 签名 App 后若全局按键失效，请移除旧授权条目，再添加准确的 `/Applications/DisplayDJ.app`；若系统要求输入监控，也请允许，完成后退出并重新打开 DisplayDJ。完整安装说明与兼容边界见[发布说明](docs/RELEASE-2026-11-06.md)。

### 安装命令行工具

ZIP 和 DMG 中的 CLI 位于 App 包内，不会自动安装到 PATH。将 `DisplayDJ.app` 放入 `/Applications` 后，可直接运行：

```bash
/Applications/DisplayDJ.app/Contents/MacOS/display-cli doctor --json
```

若希望在任意目录输入 `display-cli`，把包内 CLI 复制到用户目录（无需启动 App）：

```bash
mkdir -p "$HOME/.local/bin"
cp /Applications/DisplayDJ.app/Contents/MacOS/display-cli "$HOME/.local/bin/display-cli"
export PATH="$HOME/.local/bin:$PATH"
display-cli version --json
display-cli doctor --json
```

将 `export PATH="$HOME/.local/bin:$PATH"` 添加到 `~/.zshrc`，让新终端也能找到命令。更新 App 后再次复制即可更新 CLI；旧脚本需要 `displaydj` 时，同样复制 `Contents/MacOS/displaydj`。只使用 CLI 的用户也可从 ZIP 的 App 包内复制该文件，无需安装或打开菜单栏 App。首次执行仍受 macOS 下载安全检查约束。

### CLI 日常使用

以下命令使用已安装到 PATH 的 `display-cli`。将 `UUID` 和 `MODE_ID` 替换为查询结果中的实际值。

```bash
display-cli doctor --json
display-cli displays --json

# 从 displays 输出复制目标 UUID；亮度值是 0…1 或显式百分比
display-cli brightness set 60% --display 'uuid:<UUID>'
display-cli brightness set +5% --display 'uuid:<UUID>'
display-cli brightness restore

# 只在一个命令运行期间保持唤醒
display-cli keepawake run -- make test

# 把开始、运行、完成与恢复交给任务生命周期
# 默认配置会改变显示器亮度，先检查 config show
display-cli config show
display-cli agent run --label 'test suite' -- make test
```

### 可选后台服务

普通 CLI 操作不需要服务。HTTP 接入、命令退出后仍需保持的 Gamma 调光与租约、以及跨命令管理 Agent 会话时，再启动本地服务。设置窗口也有显式启动按钮；结束时可用 CLI 停止。只有明确需要登录后自动启动时才安装登录项。

```bash
display-cli serve --detach
display-cli daemon status
display-cli daemon stop

# 可选：登录后自动启动；关闭自动启动请运行 daemon uninstall
display-cli daemon install
display-cli daemon uninstall
```

只有需要持续状态或 HTTP 接入时才运行后台服务；App 不会自动安装登录项或启动服务。若已通过 `daemon install` 安装登录项，`daemon stop` 后服务会重新启动；使用 `daemon uninstall` 关闭自动启动。模块关系与迁移说明见[架构文档](docs/ARCHITECTURE.md)。

## 从 App 或 CLI 主动断开显示器

当操作可用且安全时，每张在线显示器卡片都提供断开按钮。由 DisplayDJ 断开的屏幕会保留在“已断开的显示器”区域，并提供“重新连接”入口。CLI 提供相同流程和适合脚本处理的结构化输出：

```bash
# 先查找目标显示器的稳定 UUID
display-cli displays --json

# 让单台显示器退出 macOS 桌面，之后再重新连接
display-cli disconnect --display 'uuid:<UUID>'
display-cli connect --display 'uuid:<UUID>'
```

断开操作一次只接受一个稳定目标。DisplayDJ 不会断开镜像屏或最后一块在线屏幕；如果拓扑核验失败，重连记录仍会保留，便于之后恢复目标显示器。

## 更多显示控制

DisplayDJ 提供外屏对比度与音量、系统已有显示模式的选择，以及命名亮度预设。主 CLI 和 HTTP 均提供这些功能；菜单栏可打开“显示设置与预设”窗口。相关写入支持 `--dry-run` 预演。v1.0.0 在一台 HP D27k 的当前连接上完成 DDC 亮度、对比度的小幅写入、独立回读和恢复；这项结果不能推广到其他显示器或连接方式。

```bash
# 单独使用 CLI，不需要先打开菜单栏 App
display-cli volume get --display external --json
display-cli contrast set 60% --display 'uuid:<UUID>' --dry-run --json
display-cli modes list --display main --json
display-cli modes set MODE_ID --display 'uuid:<UUID>' --dry-run --json

# 保存当前亮度，预演后应用；Gamma 预设实际应用需要本地服务
display-cli profile save work
display-cli profile apply work --dry-run --json
display-cli profile apply work

# 打开已安装 App 的显示设置窗口
open -a DisplayDJ --args --display-tools
```

## 可以依赖什么

- **身份匹配**：DDC 使用 DisplayDJ 的服务与显示器身份关联，不再按两份枚举列表的位置配对。旧 `ddcServiceIndex` 配置会被拒绝，避免误控另一块屏幕。
- **写后验证**：DDC 写入前读取基线，写入后核验读回值；失败尝试恢复并报告结果，不用请求值冒充读回值。
- **跨进程协调**：App、主 CLI、兼容 CLI 的 DDC 操作共用本机用户锁。进程退出自动释放；等待超时返回 busy，不强行争用硬件。
- **恢复可重试**：断开的显示器或失败的恢复会保留快照；1.0.1 在你手动接管屏幕时，也会退役该屏旧 Agent 的恢复点。
- **本地接口**：HTTP 仅在 loopback 接口工作，默认要求令牌。配置与令牌默认在 `~/.displaydj/`。
- **断开保护**：拒绝批量断开、镜像屏断开和最后一块在线显示器断开。

恢复不等于绝对保证。SIGKILL 无法执行清理；快照可用于之后显式恢复。DDC/私有系统 API 可能卡住或因设备、线缆、macOS 版本变化而不可用。Gamma 是软件变暗，需要进程常驻，不能冒充硬件背光调节。

## 兼容范围

| 能力 | 当前边界 |
| --- | --- |
| Apple Silicon 外屏 DDC | 共用 DisplayDJ 读写实现；v1.0.0 在 HP D27k 当前连接验证了亮度和对比度写入、回读与恢复；该屏音量不支持 DDC 调节 |
| 内建屏亮度 | Full / Lite 均使用原生 DisplayServices；Lite 已在本机 Apple M1 通过 GUI 调节、独立回读和精确原值恢复，不扩展为外屏 DDC 兼容结论 |
| Intel 外屏 DDC | 未实现生产读写路径；可能使用软件 Gamma |
| macOS 13/14 | 构建目标从 13 起；v1.0.0 只在本机 macOS 27 实测，尚无最低版本的安装与硬件验收 |
| 显示器断开 / 重连 | 依赖私有 API；v1.0.0 在此前 Dell 当前连接上完成断开、重连与拓扑回读，其他设备尚无此证据 |
| App 与 Agent 同时调光 | 1.0.1 支持逐屏手动亮度优先：已有 Agent 会话跳过该屏的后续调节与恢复。App、CLI 和服务须使用相同版本与状态目录；v1.0.0 无此行为 |
| 分发 | arm64 ZIP、DMG 与 SHA-256；ad-hoc 签名且未公证，尚未验证双架构或 Developer ID 签名 |

## 开发与打包

### 从源码构建

需要 macOS 13+、Swift 6.0+ 工具链和 Python 3（仅打包与烟雾测试）。首次构建需要获取 Apple 的 `swift-argument-parser`；主 CLI、硬件内核和 HTTP 层本身不使用该依赖。

#### 菜单栏 App

```bash
swift build
bash scripts/build-app.sh
open '.build/DisplayDJ.app'
```

#### 独立 CLI

```bash
swift build -c release --product display-cli
bin_dir="$(swift build -c release --show-bin-path)"
mkdir -p "$HOME/.local/bin"
cp "$bin_dir/display-cli" "$HOME/.local/bin/display-cli"
export PATH="$HOME/.local/bin:$PATH"
display-cli version --json
```

GitHub Actions 在 `macos-15` 上对每次 push 和 pull request 执行与本地相同的核心检查：

```bash
swift build
swift test
python3 scripts/smoke.py
bash scripts/build-app.sh

# 可选：生成本机架构、ad-hoc 签名的 ZIP 或 DMG
bash scripts/package.sh
bash scripts/package-dmg.sh
```

测试覆盖两套原有测试及整合边界；烟雾测试使用独立状态目录，只读探测真实屏幕并验证服务鉴权与退出。`package.sh` 和 `package-dmg.sh` 默认输出 `outputs/displaydj-<版本>-macos-<架构>.*` 与校验和；已有同名文件时会拒绝覆盖，可设置 `DISPLAYDJ_OUTPUT_DIR` 选择新目录。它们不上传 GitHub，也不修改 Applications。

- [CLI / HTTP 参考](docs/API.md)
- [Agent 接入](docs/AGENT-INTEGRATION.md)
- [架构与迁移](docs/ARCHITECTURE.md)
- [来源与许可](docs/PROVENANCE.md)
- [验证结果](docs/VALIDATION.md)
- [Full 1.2.0 / Lite 0.3.0 发布说明](docs/RELEASE-2026-11-06.md)
- [1.1.0 发布说明](docs/RELEASE-NOTES-1.1.0.md)
- [1.0 验收清单](docs/RELEASE-1.0-CHECKLIST.md)
- [设备分阶段验证](docs/DEVICE-VALIDATION.md)
- [双屏界面验收步骤](docs/GUI-ACCEPTANCE-1.0.md)
- [Dell D2720DS 探测记录](docs/HARDWARE.md)
- [后续里程碑](docs/ROADMAP.md)

## 许可与致谢

MIT，完整许可见 [LICENSE](LICENSE) 与 [LICENSES](LICENSES)。部分实现派生自 MonitorControl，项目保留 **MonitorControl Contributors** 的版权与许可声明；各模块的来源见[来源与许可](docs/PROVENANCE.md)。

维护者 GitHub：[@hellowmq](https://github.com/hellowmq)。项目仓库：[hellowmq/displaydj](https://github.com/hellowmq/displaydj)。
