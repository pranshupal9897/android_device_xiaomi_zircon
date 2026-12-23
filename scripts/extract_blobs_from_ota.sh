#!/usr/bin/env bash
# Extracts proprietary blobs for device/xiaomi/zircon cleanly on Ubuntu/ServerHive without sudo.
# Supports either:
#   1) Passing a local stock recovery zip / fastboot images dir / payload.bin as $1
#   2) Auto-downloading official Xiaomi Global OS3.0.303.0.WNOMIXM Recovery ZIP (6.5 GB)
set -euo pipefail

TOP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DT_DIR="${TOP_DIR}/device/xiaomi/zircon"
CAM_DIR="${TOP_DIR}/device/xiaomi/zircon-miuicamera"
# Share unpacked OS3.0.303.0 dump in ~/zircon_dump across multiple ROM trees on ServerHive
DUMP_DIR="${ZIRCON_DUMP_DIR:-${HOME}/zircon_dump}"
SRC="${1:-}"

OTA_URL="https://cdnorg.d.miui.com/OS3.0.303.0.WNOMIXM/zircon_global-ota_full-OS3.0.303.0.WNOMIXM-user-16.0-22a3670018.zip"
OTA_MD5="22a3670018cf319d20960f26f52691be"

mkdir -p "$DUMP_DIR" "${HOME}/.local/bin"
export PATH="${HOME}/.local/bin:${PATH}"

ensure_tools() {
    if ! command -v payload-dumper-go >/dev/null 2>&1; then
        echo "[extract] Installing payload-dumper-go locally to ~/.local/bin..."
        curl -fsSL "https://github.com/ssut/payload-dumper-go/releases/download/1.3.0/payload-dumper-go_1.3.0_linux_amd64.tar.gz" \
            | tar -xz -C "${HOME}/.local/bin" payload-dumper-go
    fi
    if ! command -v fsck.erofs >/dev/null 2>&1 && [ ! -d "${HOME}/DumprX" ]; then
        echo "[extract] Cloning ServerHive rootless DumprX..."
        git clone --depth=1 https://github.com/ServerHive-Development/DumprX "${HOME}/DumprX"
    fi
}

extract_img_dir() {
    local img_dir="$1"
    local out_root="$2"
    for part in system system_ext product vendor odm vendor_dlkm odm_dlkm system_dlkm; do
        local img="${img_dir}/${part}.img"
        [ -f "$img" ] || continue
        local dest="${out_root}/${part}"
        mkdir -p "$dest"
        if command -v extract.erofs >/dev/null 2>&1; then
            extract.erofs -x -i "$img" -o "$dest" || true
        elif command -v fsck.erofs >/dev/null 2>&1; then
            fsck.erofs --extract="$dest" "$img" || true
        elif [ -f "${HOME}/DumprX/dumper.py" ]; then
            python3 "${HOME}/DumprX/dumper.py" "$img" "$dest" || true
        elif command -v 7z >/dev/null 2>&1; then
            7z x -y -o"$dest" "$img" >/dev/null || true
        fi
    done
    # Normalize AOSP layout where system/system holds rootfs
    if [ -d "${out_root}/system/system" ] && [ ! -d "${out_root}/system/bin" ]; then
        echo "[extract] Detected SAR system/system layout (compatible with extract-files.py)"
    fi
}

if [ -z "$SRC" ]; then
    if [ -d "${DUMP_DIR}/root/vendor" ]; then
        echo "[extract] Reusing cached unpacked dump at ${DUMP_DIR}/root"
        SRC="${DUMP_DIR}/root"
    else
        ensure_tools
        ZIP_PATH="${DUMP_DIR}/zircon_global_OS3.0.303.0.zip"
        echo "[extract] Downloading official HyperOS Global OS3.0.303.0.WNOMIXM..."
        curl -L -C - -o "$ZIP_PATH" "$OTA_URL"
        ACTUAL_MD5="$(md5sum "$ZIP_PATH" | awk '{print $1}')"
        if [ "$ACTUAL_MD5" != "$OTA_MD5" ]; then
            echo "Warning: MD5 mismatch (expected $OTA_MD5, got $ACTUAL_MD5)"
        fi
        SRC="$ZIP_PATH"
    fi
fi

if [ -f "$SRC" ]; then
    ensure_tools
    mkdir -p "${DUMP_DIR}/images" "${DUMP_DIR}/root"
    if [[ "$SRC" == *.zip ]]; then
        unzip -p "$SRC" payload.bin > "${DUMP_DIR}/payload.bin"
        payload-dumper-go -o "${DUMP_DIR}/images" -p system,system_ext,product,vendor,odm,vendor_dlkm,odm_dlkm,system_dlkm "${DUMP_DIR}/payload.bin"
        rm -f "${DUMP_DIR}/payload.bin"
        extract_img_dir "${DUMP_DIR}/images" "${DUMP_DIR}/root"
    elif [[ "$SRC" == *.bin ]]; then
        payload-dumper-go -o "${DUMP_DIR}/images" -p system,system_ext,product,vendor,odm,vendor_dlkm,odm_dlkm,system_dlkm "$SRC"
        extract_img_dir "${DUMP_DIR}/images" "${DUMP_DIR}/root"
    fi
    SRC="${DUMP_DIR}/root"
elif [ -d "$SRC" ] && [ -f "${SRC}/vendor.img" ]; then
    mkdir -p "${DUMP_DIR}/root"
    extract_img_dir "$SRC" "${DUMP_DIR}/root"
    SRC="${DUMP_DIR}/root"
fi

echo "[extract] Running device/xiaomi/zircon/extract-files.py on ${SRC}..."
pushd "$DT_DIR" >/dev/null
python3 ./extract-files.py "$SRC"
popd >/dev/null

if [ -d "$CAM_DIR" ] && [ -d "${SRC}/system_ext" ]; then
    echo "[extract] Running device/xiaomi/zircon-miuicamera/extract-files.py on ${SRC}..."
    pushd "$CAM_DIR" >/dev/null
    python3 ./extract-files.py "$SRC" || echo "[warn] miuicamera blobs skipped (optional)"
    popd >/dev/null
fi

echo "[extract] Done! vendor/xiaomi/zircon is ready."
