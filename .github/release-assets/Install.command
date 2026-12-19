#!/bin/zsh
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
APP="$HERE/MacKit.app"
test -d "$APP"
/usr/bin/codesign --verify --deep --strict "$APP"
echo "请将 MacKit 拖入应用程序文件夹。如需替换旧版，请在访达中确认。"
/usr/bin/open /Applications
/usr/bin/open -R "$APP"
