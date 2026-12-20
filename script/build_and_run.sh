#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p outputs work
swiftc -D CLI -parse-as-library -module-cache-path "$PWD/work/modules" Chartbook.swift Transposition.swift Stage.swift MusicInk.swift StageLayout.swift CLI.swift -o outputs/chartbook
if [[ "${1:-}" == cli ]]; then exit 0; fi
app=outputs/Chartbook.app
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
mkdir -p work/Chartbook.iconset
swiftc -module-cache-path "$PWD/work/modules" script/Icon.swift -o work/icon
work/icon
for n in 16 32 128 256 512; do
    sips -z "$n" "$n" work/icon.png --out "work/Chartbook.iconset/icon_${n}x${n}.png" >/dev/null
    sips -z "$((2*n))" "$((2*n))" work/icon.png --out "work/Chartbook.iconset/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns work/Chartbook.iconset -o "$app/Contents/Resources/Chartbook.icns"
cp Info.plist "$app/Contents/"
swiftc -parse-as-library -module-cache-path "$PWD/work/modules" Chartbook.swift Transposition.swift Stage.swift MusicInk.swift StageLayout.swift script/StageTests.swift -o "$app/Contents/MacOS/Chartbook"
codesign --force --sign - "$app"
if [[ "${1:-}" == test ]]; then "$app/Contents/MacOS/Chartbook" --test; else open "$app"; fi
