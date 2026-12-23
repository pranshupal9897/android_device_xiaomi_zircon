#!/usr/bin/env bash
# Switch device/xiaomi/zircon product profile & local_manifests branch safely.
set -euo pipefail

DT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOP_DIR="$(cd "${DT_DIR}/../../.." 2>/dev/null && pwd || true)"
ROM="${1:-}"

if [ -z "$ROM" ]; then
    echo "Usage: $0 <lineage|lunaris|rr|rising|crdroid|infinity|evolution>"
    exit 1
fi

PROFILE="${DT_DIR}/rom_profiles/${ROM}.mk"
if [ ! -f "$PROFILE" ]; then
    echo "Error: Unknown ROM profile '$ROM' (expected: lineage, lunaris, rr, rising, crdroid, infinity, evolution)"
    exit 1
fi

# Lunaris OS & RisingOS Revived use lineage_zircon in envsetup.sh; ResurrectedRemixOS uses rr_zircon
case "$ROM" in
    lunaris|rising|lineage)
        PRODUCT_PREFIX="lineage"
        ;;
    rr)
        PRODUCT_PREFIX="rr"
        ;;
    *)
        PRODUCT_PREFIX="$ROM"
        ;;
esac

TARGET_MK="${PRODUCT_PREFIX}_zircon.mk"
cp "$PROFILE" "${DT_DIR}/${TARGET_MK}"

cat > "${DT_DIR}/AndroidProducts.mk" <<'APEOF'
#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/__TARGET_MK__

COMMON_LUNCH_CHOICES := \
    __PREFIX___zircon-user \
    __PREFIX___zircon-userdebug \
    __PREFIX___zircon-eng
APEOF
sed -i "s/__TARGET_MK__/${TARGET_MK}/g; s/__PREFIX__/${PRODUCT_PREFIX}/g" "${DT_DIR}/AndroidProducts.mk"

# Detect Android SDK / Lineage branch (Android 17+ moved SDK flag to build/release)
SDK_VER=""
if [ -n "${TOP_DIR}" ] && [ -f "${TOP_DIR}/build/make/core/version_defaults.mk" ]; then
    SDK_VER="$(grep -E '^PLATFORM_SDK_VERSION\s*:=' "${TOP_DIR}/build/make/core/version_defaults.mk" | awk '{print $NF}' | tr -d '[:space:]' || true)"
elif [ -n "${TOP_DIR}" ] && [ -f "${TOP_DIR}/build/release/flag_values/cp2a/RELEASE_PLATFORM_SDK_VERSION.textproto" ]; then
    SDK_VER="37"
fi

HW_BRANCH="lineage-23.2"
if [ -n "$SDK_VER" ] && [ "$SDK_VER" -ge 37 ] 2>/dev/null; then
    HW_BRANCH="lineage-24.0"
elif { [ "$ROM" = "rr" ] || [ "$ROM" = "rising" ]; } && [ -z "$SDK_VER" ]; then
    HW_BRANCH="lineage-24.0"
fi

if [ -n "${TOP_DIR}" ] && [ -d "${TOP_DIR}/.repo/local_manifests" ] && [ -f "${TOP_DIR}/.repo/local_manifests/zircon.xml" ]; then
    sed -i "s/revision=\"lineage-[0-9.]*\"/revision=\"${HW_BRANCH}\"/g" "${TOP_DIR}/.repo/local_manifests/zircon.xml" || true
    echo "[switch_rom] Updated .repo/local_manifests/zircon.xml hardware branch to ${HW_BRANCH} (SDK=${SDK_VER:-unknown})"
fi

# Guard Lineage-only RRO resources when building on non-Lineage AOSP Settings/SystemUI
if [ -n "${TOP_DIR}" ] && [ -d "${TOP_DIR}/packages/apps/Settings/res" ]; then
    if ! grep -rq "config_show_peak_refresh_rate_switch" "${TOP_DIR}/packages/apps/Settings/res"; then
        sed -i '/config_show_peak_refresh_rate_switch/d' "${DT_DIR}/rro_overlays/SettingsResZircon/res/values/config.xml" || true
        echo "[switch_rom] Pruned Lineage-specific config_show_peak_refresh_rate_switch for AOSP Settings compatibility"
    fi
fi

if [ -n "${TOP_DIR}" ] && [ -d "${TOP_DIR}/frameworks/base/packages/SystemUI/res" ]; then
    if ! grep -rq "doze_proximity_sensor_supported" "${TOP_DIR}/frameworks/base/packages/SystemUI/res"; then
        sed -i '/doze_proximity_sensor_supported/d' "${DT_DIR}/rro_overlays/SystemUIResZircon/res/values/dimens.xml" || true
    fi
fi

# Guard ATV-only RemoteButtons in lineage-24.0 hardware/xiaomi when device/lineage/atv is absent
if [ -n "${TOP_DIR}" ] && [ ! -d "${TOP_DIR}/device/lineage/atv" ]; then
    if [ -f "${TOP_DIR}/hardware/xiaomi/packages/RemoteButtons/Android.bp" ]; then
        mv "${TOP_DIR}/hardware/xiaomi/packages/RemoteButtons/Android.bp" \
           "${TOP_DIR}/hardware/xiaomi/packages/RemoteButtons/Android.bp.disabled"
        echo "[switch_rom] Disabled ATV-only hardware/xiaomi/packages/RemoteButtons/Android.bp (no device/lineage/atv)"
    fi
fi

# On lineage-24.0+ (Android 17), hardware/mediatek builds MediaTek HIDL/AIDL libs from source (avoid prebuilt partition conflicts)
MTK_SRC_HAL_LIBS=(
    "vendor/lib/vendor.mediatek.hardware.bluetooth.audio-V1-ndk.so"
    "vendor/lib64/vendor.mediatek.hardware.bluetooth.audio-V1-ndk.so"
    "vendor/lib/vendor.mediatek.hardware.bluetooth.audio@2.1.so"
    "vendor/lib64/vendor.mediatek.hardware.bluetooth.audio@2.1.so"
    "vendor/lib/vendor.mediatek.hardware.bluetooth.audio@2.2.so"
    "vendor/lib64/vendor.mediatek.hardware.bluetooth.audio@2.2.so"
    "vendor/lib64/vendor.mediatek.hardware.lbs@1.0.so"
    "vendor/lib/vendor.mediatek.hardware.netdagent@1.0.so"
    "vendor/lib64/vendor.mediatek.hardware.netdagent@1.0.so"
)
for _lib in "${MTK_SRC_HAL_LIBS[@]}"; do
    _esc="${_lib//./\.}"
    if [ "${HW_BRANCH}" = "lineage-24.0" ]; then
        sed -i "s|^${_esc}$|# ${_lib}|" "${DT_DIR}/proprietary-files.txt"
    else
        sed -i "s|^# *${_esc}$|${_lib}|" "${DT_DIR}/proprietary-files.txt"
    fi
done

# On lineage-24.0+ (Android 17), AOSP dropped android.frameworks.displayservice@1.0; use vendor prebuilt blob
if [ "${HW_BRANCH}" = "lineage-24.0" ]; then
    sed -i "s|^# Built from AOSP HIDL: vendor/lib64/android\.frameworks\.displayservice@1\.0\.so$|vendor/lib64/android.frameworks.displayservice@1.0.so|" "${DT_DIR}/proprietary-files.txt"
else
    sed -i "s|^vendor/lib64/android\.frameworks\.displayservice@1\.0\.so$|# Built from AOSP HIDL: vendor/lib64/android.frameworks.displayservice@1.0.so|" "${DT_DIR}/proprietary-files.txt"
fi

echo "[switch_rom] Active target set to ${PRODUCT_PREFIX}_zircon (profile=${ROM}, branch=${HW_BRANCH})"
