import os
import shutil
import subprocess
import sys

APP_NAME = '链接解析下载器'

# Linux 上没有 os.startfile：用 xdg-open / gio open 打开文件、文件夹和链接。
if not hasattr(os, 'startfile'):
    def _startfile(path):
        import shlex
        opener = shutil.which('xdg-open')
        cmd = [opener, str(path)] if opener else [shutil.which('gio') or 'gio', 'open', str(path)]
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

    os.startfile = _startfile
APP_VERSION = '2.7.0'
