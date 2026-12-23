#!/usr/bin/env bash
# Zero-touch ServerHive bare-metal AOSP ROM setup & build script for Redmi Note 13 Pro+ 5G (zircon).
# Follow ServerHive rules: NEVER pass -j flags to repo sync, mka, or brunch.
set -euo pipefail

ROM="${1:-lineage}"
VARIANT="${2:-userdebug}"
ROM_DIR="$(pwd)"

if [ ! -f "${ROM_DIR}/build/envsetup.sh" ]; then
    echo "Error: Run this script from the root of your synced ROM source tree (e.g. ~/lunaris, ~/rr, or ~/rising)."
    echo "Usage: bash scripts/vps_setup_and_build.sh <lineage|lunaris|rr|rising|crdroid|infinity|evolution> [userdebug|user]"
    exit 1
fi

case "$ROM" in
    lunaris|rising|lineage) PRODUCT_PREFIX="lineage" ;;
    rr) PRODUCT_PREFIX="rr" ;;
    *) PRODUCT_PREFIX="$ROM" ;;
esac

echo "=== [1/5] Installing local_manifests/zircon.xml ==="
mkdir -p "${ROM_DIR}/.repo/local_manifests"
cp -f "${ROM_DIR}/local_manifests/zircon.xml" "${ROM_DIR}/.repo/local_manifests/zircon.xml"

echo "=== [2/5] Selecting ROM profile (${ROM} -> ${PRODUCT_PREFIX}_zircon) & matching hardware branches ==="
bash "${ROM_DIR}/device/xiaomi/zircon/switch_rom.sh" "${ROM}"

echo "=== [3/5] Syncing hardware/kernel/compat trees (auto thread scaling, no -j) ==="
repo sync --force-sync --no-tags --no-clone-bundle hardware/mediatek hardware/xiaomi hardware/lineage/compat device/mediatek/sepolicy_vndr kernel/xiaomi/zircon kernel/xiaomi/zircon-modules

echo "=== [4/5] Verifying proprietary vendor blobs ==="
if [ ! -f "${ROM_DIR}/vendor/xiaomi/zircon/zircon-vendor.mk" ]; then
    echo "vendor/xiaomi/zircon missing; extracting official OS3.0.303.0 blobs now..."
    bash "${ROM_DIR}/scripts/extract_blobs_from_ota.sh"
fi

echo "=== [5/5] Starting compilation (${PRODUCT_PREFIX}_zircon-${VARIANT}) ==="
set +u
source "${ROM_DIR}/build/envsetup.sh"
LUNCH_DONE=0
for rel in bp4a bp3a bp2a ap4a; do
    if lunch "${PRODUCT_PREFIX}_zircon-${rel}-${VARIANT}" 2>/dev/null; then
        echo "Using release target ${PRODUCT_PREFIX}_zircon-${rel}-${VARIANT}"
        LUNCH_DONE=1
        break
    fi
done
if [ "$LUNCH_DONE" -eq 0 ]; then
    lunch "${PRODUCT_PREFIX}_zircon-${VARIANT}"
fi
set -u

mka bacon
