#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="${CLIPLOCATE_APP_PATH:-$PWD/dist/ClipLocate.app}"
output_dir="${CLIPLOCATE_OUTPUT_DIR:-$PWD/dist}"
mkdir -p "$output_dir"
sh tools/check-app.sh "$app"
python="${PACKAGING_PYTHON:-$PWD/.build/dmg-tools/bin/python3}"
if ! "$python" -c 'import dmgbuild, ds_store, mac_alias' 2>/dev/null; then
    printf '%s\n' '请按 README 安装 DMG 打包工具，或用 PACKAGING_PYTHON 指定已配置的 Python。' >&2
    exit 1
fi
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$app/Contents/Info.plist")
product=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$app/Contents/Info.plist")
arch=$(lipo -archs "$app/Contents/MacOS/VideoLibrary")
case "$arch" in
    arm64) device=AppleSilicon ;;
    x86_64) device=Intel ;;
    'arm64 x86_64'|'x86_64 arm64') device=Universal ;;
    *) printf '%s\n' "不支持的应用架构 $arch" >&2; exit 1 ;;
esac
artifact_product=$(printf '%s' "$product" | tr -d ' ')
name="$artifact_product-$version-Mac-$device.dmg"
stage=$(mktemp -d /tmp/video-search-dmg.XXXXXX)
mount="$stage/mounted"
mounted=false
cleanup() {
    if [ "$mounted" = true ] && ! hdiutil detach -quiet "$mount"; then
        printf '无法卸载校验镜像，保留暂存目录 %s\n' "$stage" >&2
        return
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/.build/ModuleCache}" \
    /usr/bin/swift Resources/Installer/background.swift "$stage/background.png" "$minimum" "$product"
DITTONORSRC=1 "$python" -B -m dmgbuild -s Resources/Installer/layout.py -D app="$app" \
    -D background="$stage/background.png" "$product $version" "$stage/$name"
hdiutil verify -quiet "$stage/$name"
if [ -n "${DEVELOPER_ID_APPLICATION:-}" ]; then
    codesign --force --sign "$DEVELOPER_ID_APPLICATION" --timestamp "$stage/$name"
    codesign --verify --strict "$stage/$name"
fi
mkdir "$mount"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount" "$stage/$name"
mounted=true
"$python" -B Resources/Installer/layout.py "$mount" "${app##*/}"
codesign --verify --deep --strict "$mount/${app##*/}"
hdiutil detach -quiet "$mount"
mounted=false
(cd "$stage" && shasum -a 256 "$name" > "$name.sha256")
mv -f "$stage/$name" "$stage/$name.sha256" "$output_dir/"
printf '%s\n' "$output_dir/$name"
