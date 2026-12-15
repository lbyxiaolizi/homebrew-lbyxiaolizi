# homebrew-lbyxiaolizi

面向 [`cnb-cli`（`cnb`）](https://github.com/lbyxiaolizi/cnb-cli) 的官方 Homebrew Tap 软件源，提供 macOS 与 Linux 预编译二进制极速安装、Shell 自动补全集成及源码 `--HEAD` 构建支持。

## 快速安装

无需提前 `brew tap`，一行命令即可直接安装：

```bash
brew install lbyxiaolizi/lbyxiaolizi/cnb
```

同时支持通过别名 `cnb-cli`（`Aliases/cnb-cli`）安装，效果完全等价：

```bash
brew install lbyxiaolizi/lbyxiaolizi/cnb-cli
```

或者先添加 Tap 源再安装：

```bash
brew tap lbyxiaolizi/lbyxiaolizi
brew install cnb
```

> **提示（Homebrew 7+）**：若终端提示 `Refusing to load formula ... from untrusted tap lbyxiaolizi/lbyxiaolizi`，请先执行 `brew trust --tap lbyxiaolizi/lbyxiaolizi` 信任本 Tap 源后再安装。

安装完成后验证版本与认证状态：

```bash
cnb --version
cnb auth login
```

## 支持平台与架构

Formula 会自动根据当前系统与 CPU 架构下载对应的官方预编译归档（零编译耗时）：

| 操作系统 | CPU 架构 | 预编译归档 Target |
| --- | --- | --- |
| macOS | Apple Silicon（`arm64` / M 系列） | `aarch64-apple-darwin` |
| macOS | Intel（`x86_64`） | `x86_64-apple-darwin` |
| Linux（Homebrew on Linux） | ARM64（`aarch64`，静态 `musl`） | `aarch64-unknown-linux-musl` |
| Linux（Homebrew on Linux） | x86_64（静态 `musl`） | `x86_64-unknown-linux-musl` |

## Shell 自动补全

安装 `cnb` 时会自动将 `bash`、`zsh`、`fish` 补全脚本部署至 Homebrew 标准补全目录：

* **Zsh**：若尚未开启 Homebrew 补全路径，可在 `~/.zshrc`（位于 `compinit` 之前）加入：
  ```zsh
  if type brew &>/dev/null; then
    FPATH="$(brew --prefix)/share/zsh/site-functions:${FPATH}"
    autoload -Uz compinit && compinit
  fi
  ```
* **Bash**：配合 `brew install bash-completion@2` 自动加载 `$(brew --prefix)/etc/bash_completion.d/cnb`。
* **Fish**：自动加载 `$(brew --prefix)/share/fish/vendor_completions.d/cnb.fish`，开箱即用。

## 升级、源码构建与卸载

```bash
# 升级至最新正式版
brew update && brew upgrade cnb

# 从上游 main 分支最新源码编译安装（自动拉取 Rust 工具链并生成补全脚本）
brew install --HEAD lbyxiaolizi/lbyxiaolizi/cnb

# 卸载软件包
brew uninstall cnb

# 移除本 Tap 软件源（可选）
brew untap lbyxiaolizi/lbyxiaolizi
```

## 维护者自动化指南

本仓库内置完整的版本同步与公式质量校验工作流：

1. **本地一键更新版本与四平台 SHA-256（`scripts/update-cnb.sh`）**：
   自动拉取上游 GitHub Release 的 `SHA256SUMS.txt`，校验 64 位十六进制摘要并精确更新 `Formula/cnb.rb`：
   ```bash
   # 自动探测上游最新正式版（releases/latest）
   ./scripts/update-cnb.sh

   # 或显式指定目标版本标签
   ./scripts/update-cnb.sh v0.1.0
   ```
2. **自动追新工作流（`.github/workflows/bump-cnb.yml`）**：
   * **定时巡检**：每日 `04:17 UTC`（`schedule`）自动检查 `lbyxiaolizi/cnb-cli` 最新 Release 并提交更新；
   * **手动触发（`workflow_dispatch`）**：`gh workflow run bump-cnb.yml -f tag=v0.1.0`；
   * **跨仓联动触发（`repository_dispatch`）**：接收 `event_type: cnb-cli-release`（可选 `client_payload.tag`）即时推送新版本。
3. **跨平台安装与风格门禁（`.github/workflows/ci.yml`）**：
   每次推送与 PR 均在 `macos-latest` 与 `ubuntu-latest` 双矩阵上执行 `brew style`、`brew audit --strict lbyxiaolizi/lbyxiaolizi/cnb`、`brew install cnb`、`brew test cnb` 及别名 `cnb-cli` 安装验证。

## 开源许可

[MIT](./LICENSE)
