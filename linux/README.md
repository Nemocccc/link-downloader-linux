# Linux 版（非官方）

原项目只维护 Windows 和 Android（见 README「平台支持说明」），这份 `linux/` 是给 Linux 用的
衍生适配：让源码能在 Linux 上正常跑起来，并提供安装 / 打包脚本。功能上等价于 Windows 版的
「视频解析下载 + 网盘解析下载」，但少了几个 Windows 专属能力（见下面的限制）。

## 安装（普通用户，不需要 root）

```bash
# 一行安装（自动拉取本仓库 linux-port 分支的源码）
curl -fsSL https://raw.githubusercontent.com/Nemocccc/link-downloader-linux/linux-port/linux/install.sh | bash

# 或者先 clone
git clone -b linux-port https://github.com/Nemocccc/link-downloader-linux.git
cd link-downloader-linux
./linux/install.sh
```

装到 `~/.local/share/link-downloader`，启动器在 `~/.local/bin/link-downloader`，
应用菜单里会出现「链接解析下载器」。数据（设置、历史、登录信息）在
`~/.local/share/VideoDownloader`。

第一次会创建 venv 并 `pip install` 约 200MB 依赖。需要系统里有 `python3`（3.10+）和 `ffmpeg`：

```bash
# Debian / Ubuntu
sudo apt install python3 python3-venv ffmpeg
# Fedora
sudo dnf install python3 ffmpeg
# Arch
sudo pacman -S python ffmpeg
```

网盘 / BT / Telegram 需要 Go 引擎 `pan/bin/pan-engine`：

```bash
# 有 Go 1.27+ 时，装的时候顺手编译
./linux/install.sh --with-engine
# 或者先单独编译
./linux/build_pan_engine.sh
```

`./linux/install.sh --uninstall` 卸载程序文件（数据目录保留）。

## 打包（解压即用 tar.gz）

```bash
./linux/build_linux.sh              # 编译引擎 + 依赖 + PyInstaller + tar.gz
./linux/build_linux.sh --skip-engine
```

产物：`dist/LinkDownloader-<版本>-linux-x86_64.tar.gz`。解压后：

```bash
tar xzf LinkDownloader-*-linux-x86_64.tar.gz
cd link-downloader
./link-downloader       # 直接运行
./install.sh            # 或者装进应用菜单
```

包内不包含 ffmpeg，运行时用系统的 `ffmpeg` / `ffprobe`（放在 PATH 里就行）。

## 为了能在 Linux 跑，改了哪些地方

都在原有文件里加了平台判断，Windows / Android 行为不变：

| 文件 | 改动 |
| --- | --- |
| `app/config.py` | `data_root()`：非 Windows 走 XDG（`~/.local/share/VideoDownloader`）；新增 `ffmpeg_bin()` / `ffprobe_bin()`，找自带 ffmpeg 后回落到系统 PATH，`ffmpeg_dir()` 跟着改 |
| `app/__init__.py` | Linux 没有 `os.startfile`，用 `xdg-open` / `gio open` 实现一个（代码里 22 处「打开文件 / 文件夹」不用动） |
| `app/core.py` | 生成弹幕版时用 `ffmpeg_bin()`，不再拼 `ffmpeg.exe` |
| `app/danmaku.py` | ffprobe 按平台取 `ffprobe.exe` / `ffprobe` |
| `app/pan.py` | 引擎文件名按平台取 `pan-engine.exe` / `pan-engine` |
| `app/single_instance.py` | 非 Windows 用数据目录里的 `flock` 文件做单实例锁（Windows 行为不变） |

## 已知限制（Linux）

- 内置浏览器（网页资源嗅探、网站登录、Cookie 自动刷新、B站扫码登录）只在 Windows 实现，
  Linux 上这些入口不可用；Cookie 可以用 yt-dlp 自带的「从浏览器读取」。
- 登录信息 / 网盘账号没有 DPAPI，落盘是明文（`secure_store` 的 `VDS0` 格式）。
  数据目录权限是当前用户 0700 级别，但请自己注意。
- 全局快捷键（RegisterHotKey）、任务栏进度、Windows 通知的 AppUserModelID 不可用。
- 托盘图标依赖桌面环境（GNOME 需要 AppIndicator 扩展），没有托盘时「关闭到托盘」行为会失效。
- 软件内自动更新只认 Windows / Android 的发布包，Linux 上不会提示更新，升级请重新拉源码安装。
- 子进程跟随退出用的是 Windows Job Object；Linux 上没做等价处理，软件被强杀时 ffmpeg 可能残留。

## 权限 / 许可证

原项目是 GPL-3.0。发布这份改动的二进制或源码时，请遵守 GPL-3.0（公开对应源码、保留原作者署名）。
