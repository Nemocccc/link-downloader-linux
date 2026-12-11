#!/usr/bin/env bash
# 链接解析下载器 - Linux 用户级安装脚本（不需要 root）
#
# 用法：
#   ./install.sh                 源码目录里运行：把程序装到 ~/.local/share/link-downloader
#   ./install.sh --prefix DIR    换安装目录（默认 ~/.local/share/link-downloader）
#   ./install.sh --with-engine   网盘/BT/Telegram 引擎不存在时，用本机 Go 现场编译一份
#   ./install.sh --no-deps       不装 Python 依赖（已经装好、只想更新程序文件时用）
#   ./install.sh --uninstall     卸载程序文件（下载记录、登录信息保留在数据目录里）
#
# 如果这个脚本旁边就是一个打包好的目录（里面有 link-downloader 可执行文件），
# 会按「解压即用」的方式安装，不创建 venv。
# 也可以直接通过网络跑（不需要先 clone）：
#   curl -fsSL https://raw.githubusercontent.com/Nemocccc/link-downloader-linux/linux-port/linux/install.sh | bash
#   带参数时：... | bash -s -- --with-engine
set -euo pipefail

APP_TITLE="链接解析下载器"
APP_ID="link-downloader"
REPO_URL="${REPO_URL:-https://github.com/Nemocccc/link-downloader-linux.git}"
REPO_BRANCH="${REPO_BRANCH:-linux-port}"
SELF="${BASH_SOURCE[0]:-}"
if [ -n "$SELF" ] && [ -f "$SELF" ]; then
    HERE="$(cd "$(dirname "$SELF")" && pwd)"
else
    HERE=""                     # 通过 curl | bash 跑：没有本地脚本文件
fi

PREFIX="${XDG_DATA_HOME:-$HOME/.local/share}/$APP_ID"
INSTALL_DEPS=1
WITH_ENGINE=0
DO_UNINSTALL=0

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m警告:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m错误:\033[0m %s\n' "$*" >&2; exit 1; }

while [ $# -gt 0 ]; do
    case "$1" in
        --prefix)    PREFIX="${2:?--prefix 需要一个目录}"; shift 2 ;;
        --with-engine) WITH_ENGINE=1; shift ;;
        --no-deps)   INSTALL_DEPS=0; shift ;;
        --uninstall) DO_UNINSTALL=1; shift ;;
        -h|--help)   sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "不认识的参数：$1（用 --help 看用法）" ;;
    esac
done

# 找源码根目录：本脚本在 <repo>/linux/ 里；打包模式时本脚本和可执行文件同目录；
# 网络模式（curl | bash）先浅克隆一份到临时目录
if [ -n "$HERE" ] && [ -f "$HERE/../main.py" ] && [ -d "$HERE/../app" ]; then
    SRC="$(cd "$HERE/.." && pwd)"
    MODE=source
elif [ -n "$HERE" ] && { [ -x "$HERE/link-downloader" ] || [ -x "$HERE/链接解析下载器" ]; }; then
    SRC="$HERE"
    MODE=bundle
elif command -v git >/dev/null 2>&1; then
    CLONE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/link-downloader.XXXXXX")"
    trap 'rm -rf "$CLONE_DIR"' EXIT
    say "从 $REPO_URL 拉取源码（分支 $REPO_BRANCH）"
    git clone --depth 1 -b "$REPO_BRANCH" "$REPO_URL" "$CLONE_DIR/src" >&2
    SRC="$CLONE_DIR/src"
    MODE=source
else
    die "找不到程序文件，也没有 git：请先 git clone 本仓库再运行 linux/install.sh"
fi

if [ "$DO_UNINSTALL" = 1 ]; then
    say "卸载程序文件：$PREFIX"
    rm -rf "$PREFIX"
    rm -f "$HOME/.local/bin/$APP_ID"
    rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/applications/$APP_ID.desktop"
    rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/$APP_ID.png"
    command -v update-desktop-database >/dev/null 2>&1 && \
        update-desktop-database "${XDG_DATA_HOME:-$HOME/.local/share}/applications" >/dev/null 2>&1 || true
    say "已卸载。下载记录、登录信息还在 ${XDG_DATA_HOME:-$HOME/.local/share}/VideoDownloader（要彻底清掉可以手动删这个目录）"
    exit 0
fi

# ---------------------------------------------------------------- 环境检查
command -v python3 >/dev/null 2>&1 || die "没有 python3。装一下：sudo apt install python3 python3-venv  /  sudo dnf install python3"
PY="$(command -v python3)"
"$PY" - <<'EOF' || die "Python 版本太旧：需要 3.10 或更高（yt-dlp 的要求）。"
import sys
sys.exit(0 if sys.version_info >= (3, 10) else 1)
EOF

if ! "$PY" -c 'import venv' >/dev/null 2>&1; then
    die "python3 缺少 venv 模块。Debian/Ubuntu：sudo apt install python3-venv；Fedora：sudo dnf install python3"
fi

if ! command -v ffmpeg >/dev/null 2>&1 && [ ! -x "$SRC/ffmpeg/ffmpeg" ]; then
    warn "没有找到 ffmpeg：B站 / YouTube 等需要合并音视频的高清格式会下载失败。"
    warn "  安装：Debian/Ubuntu sudo apt install ffmpeg  /  Fedora sudo dnf install ffmpeg  /  Arch sudo pacman -S ffmpeg"
fi

# ---------------------------------------------------------------- 复制程序文件
if [ "$MODE" = source ]; then
    if [ "$WITH_ENGINE" = 1 ] && [ ! -x "$SRC/pan/bin/pan-engine" ]; then
        if command -v go >/dev/null 2>&1; then
            say "编译网盘引擎（Go，第一次要下载依赖，几分钟）"
            ( cd "$SRC/pan" && CGO_ENABLED=0 go build -tags nowebtorrent,purego_utp -trimpath \
                -ldflags "-s -w" -o bin/pan-engine ./cmd/pan-engine )
        else
            warn "--with-engine 给了但没有安装 Go：https://go.dev/dl/ 。跳过，网盘 / BT / Telegram 功能不可用。"
        fi
    fi
    if [ ! -x "$SRC/pan/bin/pan-engine" ]; then
        warn "没有网盘引擎 pan/bin/pan-engine：视频解析下载正常，网盘 / BT / Telegram 不可用。"
        warn "  有 Go 的话可以之后跑：linux/build_pan_engine.sh"
    fi

    say "复制程序文件到 $PREFIX"
    mkdir -p "$PREFIX"
    tar -C "$SRC" -cf - \
        --exclude='.git' --exclude='linux' --exclude='android' --exclude='dist' --exclude='build' \
        --exclude='__pycache__' --exclude='*.pyc' --exclude='.venv' --exclude='venv' --exclude='pan/gopath' \
        main.py requirements.txt app pan tools LICENSE 2>/dev/null | tar -C "$PREFIX" -xf -

    if [ "$INSTALL_DEPS" = 1 ]; then
        say "创建 Python 虚拟环境并安装依赖（约 200MB，第一次慢一点）"
        [ -x "$PREFIX/venv/bin/python" ] || "$PY" -m venv "$PREFIX/venv"
        "$PREFIX/venv/bin/python" -m pip install --upgrade pip >/dev/null
        grep -vi '^pyinstaller' "$PREFIX/requirements.txt" > "$PREFIX/requirements-linux.txt"
        "$PREFIX/venv/bin/python" -m pip install -r "$PREFIX/requirements-linux.txt"
    fi
    PYEXE="$PREFIX/venv/bin/python"
    [ -x "$PYEXE" ] || die "没有 $PYEXE：用 --no-deps 时要先自己建好 venv"
else
    say "解压即用模式：复制到 $PREFIX"
    mkdir -p "$PREFIX"
    tar -C "$SRC" -cf - --exclude='__pycache__' . | tar -C "$PREFIX" -xf -
    if [ -x "$PREFIX/link-downloader" ]; then
        PYEXE=""
    else
        die "安装包里没有 link-downloader 可执行文件"
    fi
fi

# ---------------------------------------------------------------- 启动器 / 图标 / 菜单项
say "创建启动器和菜单项"
mkdir -p "$HOME/.local/bin" \
         "${XDG_DATA_HOME:-$HOME/.local/share}/applications" \
         "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps"

if [ -n "$PYEXE" ]; then
    cat > "$PREFIX/launch.sh" <<EOF
#!/usr/bin/env bash
cd "\$(dirname "\$0")"
exec "$PYEXE" main.py "\$@"
EOF
else
    cat > "$PREFIX/launch.sh" <<'EOF'
#!/usr/bin/env bash
cd "$(dirname "$0")"
exec ./link-downloader "$@"
EOF
fi
chmod +x "$PREFIX/launch.sh"
ln -sfn "$PREFIX/launch.sh" "$HOME/.local/bin/$APP_ID"

ICON_SRC=""
for c in "$SRC/图标设计/图标_1024.png" "$SRC/app/icon.ico" "$SRC/app/icon.png"; do
    [ -f "$c" ] && ICON_SRC="$c" && break
done
if [ -n "$ICON_SRC" ]; then
    case "$ICON_SRC" in
        *.png) cp -f "$ICON_SRC" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/$APP_ID.png" ;;
        *)     command -v ffmpeg >/dev/null 2>&1 && \
               ffmpeg -loglevel error -y -i "$ICON_SRC" -vf scale=256:256 \
                      "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/$APP_ID.png" || true ;;
    esac
fi

cat > "${XDG_DATA_HOME:-$HOME/.local/share}/applications/$APP_ID.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=$APP_TITLE
Comment=视频 / 网盘链接解析下载
Exec=$PREFIX/launch.sh %U
Icon=$APP_ID
Terminal=false
Categories=Network;FileTransfer;AudioVideo;
StartupNotify=true
EOF

command -v update-desktop-database >/dev/null 2>&1 && \
    update-desktop-database "${XDG_DATA_HOME:-$HOME/.local/share}/applications" >/dev/null 2>&1 || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && \
    gtk-update-icon-cache -q "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor" >/dev/null 2>&1 || true

say "安装完成"
echo
echo "  启动：$HOME/.local/bin/$APP_ID    （或应用菜单里搜「$APP_TITLE」）"
echo "  程序：$PREFIX"
echo "  数据：${XDG_DATA_HOME:-$HOME/.local/share}/VideoDownloader（设置、历史、登录信息）"
echo
cat <<'NOTE'
Linux 版说明（非官方支持平台，原项目只维护 Windows / Android）：
  - 视频解析下载（yt-dlp 内核）功能完整。
  - 内置浏览器相关的「网页嗅探、网站登录、Cookie 自动刷新」只在 Windows 可用，Linux 上走 yt-dlp 自带的浏览器 Cookie 读取。
  - 登录信息 / 网盘账号在本机以明文保存在数据目录（Linux 没有 DPAPI），请自行注意权限。
  - 全局快捷键、任务栏进度等 Windows 专属功能不可用；托盘、通知按桌面环境而定。
NOTE
