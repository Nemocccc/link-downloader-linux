# PyInstaller 打包配置（Linux）：在仓库根目录运行
#   pyinstaller linux/build_linux.spec --noconfirm
# 和 build.spec（Windows）的区别：可执行文件叫 link-downloader、引擎叫 pan-engine（没有 .exe）、
# 图标用 PNG（Windows 用 .ico）、不把 Windows 的 PySide6 模块排除项写死（Linux 上保持一致即可）。
from PyInstaller.utils.hooks import collect_data_files, collect_submodules
import json
import os
import sys

hiddenimports = collect_submodules('yt_dlp_ejs') + ['curl_cffi']
datas = [('app/icon.ico', 'app'), ('app/fonts', 'app/fonts')] + collect_data_files('yt_dlp_ejs')

# 记下自带的 yt-dlp / 依赖库版本（app/core_update.py 在线更新内核时核对用）
import yt_dlp.version as _ytv  # noqa: E402
os.makedirs('build', exist_ok=True)
with open('build/ytdlp_version.txt', 'w', encoding='utf-8') as _f:
    _f.write(_ytv.__version__)
datas.append(('build/ytdlp_version.txt', '.'))

from importlib import metadata as _md  # noqa: E402
_deps = {}
for _name in ('curl-cffi', 'websockets', 'requests', 'urllib3', 'certifi', 'brotli', 'mutagen', 'pycryptodomex'):
    try:
        _deps[_name] = _md.version(_name)
    except _md.PackageNotFoundError:
        pass
with open('build/bundled_deps.json', 'w', encoding='utf-8') as _f:
    json.dump(_deps, _f)
datas.append(('build/bundled_deps.json', '.'))

excludes = ['tkinter', 'unittest', 'pydoc']

binaries = []
_engine = 'pan/bin/pan-engine'
if os.path.isfile(_engine):
    binaries.append((_engine, '.'))
else:
    print('警告：没有 pan/bin/pan-engine，打出来的包不含网盘 / BT / Telegram 引擎（先跑 linux/build_pan_engine.sh）')

_icon = 'app/icon.ico'
if not os.path.isfile(_icon):
    _icon = None

a = Analysis(['main.py'], pathex=['.'], hiddenimports=hiddenimports, datas=datas, binaries=binaries, excludes=excludes)
pyz = PYZ(a.pure)
exe = EXE(pyz, a.scripts, [], exclude_binaries=True, name='link-downloader', icon=_icon,
          console=False, upx=False)
coll = COLLECT(exe, a.binaries, a.datas, name='link-downloader', upx=False)
