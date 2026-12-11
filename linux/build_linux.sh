#!/usr/bin/env bash
# 在 Linux 上打一个「解压即用」的包（PyInstaller onedir + tar.gz）
#
# 用法（在仓库任意位置都能跑）：
#   linux/build_linux.sh              完整构建：编译网盘引擎 → 装依赖 → PyInstaller → 打 tar.gz
#   linux/build_linux.sh --skip-engine  不编译 Go 引擎（没有 Go / 只要视频解析时用）
#   linux/build_linux.sh --no-tar     只留 dist/link-downloader 目录
#
# 产物：dist/LinkDownloader-<版本>-linux-x86_64.tar.gz
#      解压后得到 link-downloader/ 目录（里面自带 install.sh，也可以直接 ./link-downloader 运行）
#
# 注意：这个包依赖系统的 ffmpeg（运行时用 PATH 里的 ffmpeg/ffprobe），没有内置。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
cd "$REPO"

SKIP_ENGINE=0
NO_TAR=0
for a in "$@"; do
    case "$a" in
        --skip-engine) SKIP_ENGINE=1 ;;
        --no-tar)      NO_TAR=1 ;;
        -h|--help)     sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "不认识的参数：$a" >&2; exit 2 ;;
    esac
done

say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m错误:\033[0m %s\n' "$*" >&2; exit 1; }

command -v python3 >/dev/null 2>&1 || die "没有 python3"
PY="${PYTHON:-python3}"

if [ "$SKIP_ENGINE" = 0 ]; then
    if command -v go >/dev/null 2>&1; then
        say "编译网盘引擎"
        "$HERE/build_pan_engine.sh"
    else
        say "没有 Go，跳过网盘引擎（网盘 / BT / Telegram 功能不可用）"
    fi
fi

VENV="$REPO/.venv-linux"
if [ ! -x "$VENV/bin/python" ]; then
    say "创建构建用虚拟环境 .venv-linux"
    "$PY" -m venv "$VENV"
fi
say "安装依赖（含 PyInstaller）"
"$VENV/bin/python" -m pip install --upgrade pip >/dev/null
"$VENV/bin/python" -m pip install -r requirements.txt

say "PyInstaller 打包"
rm -rf build/link-downloader dist/link-downloader
"$VENV/bin/python" -m PyInstaller linux/build_linux.spec --noconfirm --distpath dist --workpath build

VER="$("$VENV/bin/python" -c 'import sys; sys.path.insert(0,"."); from app import APP_VERSION; print(APP_VERSION)')"
OUT="dist/LinkDownloader-${VER}-linux-$(uname -m).tar.gz"

if [ "$NO_TAR" = 0 ]; then
    say "打 tar.gz"
    cp -f "$HERE/install.sh" dist/link-downloader/install.sh
    chmod +x dist/link-downloader/install.sh
    tar -C dist -czf "$OUT" link-downloader
    say "完成：$REPO/$OUT"
else
    say "完成：$REPO/dist/link-downloader"
fi

echo
echo "运行：dist/link-downloader/link-downloader"
echo "安装：cd dist/link-downloader && ./install.sh"
echo "需要系统里有 ffmpeg：sudo dnf install ffmpeg / sudo apt install ffmpeg"
