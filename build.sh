#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source env.sh
rev=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
lib=.build/tinyasr
if [[ ! -d "$lib/.git" ]]; then
  git clone --filter=blob:none --no-checkout https://github.com/dkaraush/tinyasr "$lib"
  git -C "$lib" sparse-checkout set src include
  git -C "$lib" checkout --detach "$rev"
fi
[[ "$(git -C "$lib" rev-parse HEAD)" == "$rev" ]] || { echo "Expected TinyASR $rev"; exit 1; }
cargo build --manifest-path "$lib/Cargo.toml" --release --features c-api
bash fetch.sh
stage=.build/stage
app=$stage/MacDictate.app
res=$app/Contents/Resources
mkdir -p "$res" "$app/Contents/MacOS" .build/AppIcon.iconset dist
swift Icon.swift
iconutil -c icns .build/AppIcon.iconset -o "$res/AppIcon.icns"
cp Info.plist "$app/Contents/"
cp -R Resources/*.lproj "$res/"
rm -f "$res"/*.tzf
cp .build/models/{en-ru-uk.tzf,silero_vad.onnx} NOTICE *-LICENSE.txt "$res/"
swiftc -O -import-objc-header "$lib/include/tinyasr.h" Sources/*.swift "$lib/target/release/libtinyasr.a" -o "$app/Contents/MacOS/MacDictate"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ln -sfn /Applications "$stage/Applications"
hdiutil create -ov -volname MacDictate -srcfolder "$stage" -format UDZO dist/MacDictate.dmg
hdiutil verify dist/MacDictate.dmg
