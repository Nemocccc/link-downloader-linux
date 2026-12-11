#!/usr/bin/env bash
# 编译网盘解析下载引擎（Go，源码在 pan/）：生成 pan/bin/pan-engine
# 需要 Go 1.27+（https://go.dev/dl/），和 Windows 的 编译网盘引擎.bat 参数一致。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
GO="${GO:-go}"

command -v "$GO" >/dev/null 2>&1 || {
    echo "没有找到 Go。装一个：https://go.dev/dl/ （或者用发行版包管理器：sudo dnf install golang）" >&2
    exit 1
}

cd "$REPO/pan"
mkdir -p bin
echo "==> $(command -v "$GO")  $(go env GOVERSION 2>/dev/null || true)"
# 和 CI / Windows 一致：BT 不带 WebRTC，uTP 用纯 Go 实现；CGO_ENABLED=0 生成不依赖系统库的静态单文件
CGO_ENABLED=0 "$GO" build -tags nowebtorrent,purego_utp -trimpath -ldflags "-s -w" \
    -o bin/pan-engine ./cmd/pan-engine
echo "==> 已生成 pan/bin/pan-engine"
ls -lh bin/pan-engine
