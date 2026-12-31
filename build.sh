#!/usr/bin/env bash
# ./build.sh /path/to/roblox-decrypted.ipa   ->   DeltaLite-rbx.ipa
set -euo pipefail
IPA="${1:?usage: ./build.sh <decrypted-roblox.ipa>}"
export THEOS="${THEOS:-$HOME/theos}"
[ -d "$THEOS" ] || git clone --depth 1 --recursive https://github.com/theos/theos.git "$THEOS"
command -v ldid >/dev/null || brew install ldid
command -v insert_dylib >/dev/null || { git clone --depth 1 https://github.com/Tyilo/insert_dylib.git /tmp/id && make -C /tmp/id && sudo cp /tmp/id/insert_dylib /usr/local/bin/; }
make clean >/dev/null && make -j4
DYLIB=$(find .theos -name 'DeltaLite.dylib' | head -1)
rm -rf in out; mkdir -p out
unzip -q "$IPA" -d in
APP=$(ls -d in/Payload/*.app | head -1); BIN=$(basename "$APP" .app)
cp "$DYLIB" "$APP/Frameworks/libRbxHelper.dylib"
cp Resources/Rivals.lua "$APP/Rivals.lua"
insert_dylib --inplace --strip-codesig --all-yes @executable_path/Frameworks/libRbxHelper.dylib "$APP/$BIN" >/dev/null
find "$APP" -name '*.dylib' -exec ldid -S {} \; || true
ldid -S "$APP/$BIN"
mv in/Payload out/
(cd out && zip -qry ../DeltaLite-rbx.ipa Payload)
echo "OK -> DeltaLite-rbx.ipa"
