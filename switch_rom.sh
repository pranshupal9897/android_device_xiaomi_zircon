#!/usr/bin/env bash
# Switch device/xiaomi/zircon product profile, Dual-API (A16/A17) sepolicy, overlays, and local_manifests branch safely.
set -euo pipefail

DT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOP_DIR="${2:-$(cd "${DT_DIR}/../../.." 2>/dev/null && pwd || true)}"
ROM="${1:-}"

if [ -z "$ROM" ]; then
    echo "Usage: $0 <lineage|lunaris|axion|rr|rising|crdroid|infinity|evolution> [top_dir]"
    exit 1
fi

PROFILE="${DT_DIR}/rom_profiles/${ROM}.mk"
if [ ! -f "$PROFILE" ]; then
    echo "Error: Unknown ROM profile '$ROM' (expected: lineage, lunaris, axion, rr, rising, crdroid, infinity, evolution)"
    exit 1
fi

# Lineage-derived trees (including crDroid 13 / Evolution X CNB / Axion / Lunaris / Rising) use lineage_zircon in envsetup.sh
case "$ROM" in
    axion|crdroid|evolution|lunaris|rising|lineage)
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
elif { [ "$ROM" = "rr" ] || [ "$ROM" = "rising" ] || [ "$ROM" = "crdroid" ] || [ "$ROM" = "infinity" ] || [ "$ROM" = "evolution" ]; } && [ -z "$SDK_VER" ]; then
    HW_BRANCH="lineage-24.0"
fi

if [ -n "${TOP_DIR}" ] && [ -d "${TOP_DIR}/.repo/local_manifests" ] && [ -f "${TOP_DIR}/.repo/local_manifests/zircon.xml" ]; then
    sed -i "s/revision=\"lineage-[0-9.]*\"/revision=\"${HW_BRANCH}\"/g" "${TOP_DIR}/.repo/local_manifests/zircon.xml" || true
    echo "[switch_rom] Updated .repo/local_manifests/zircon.xml hardware branch to ${HW_BRANCH} (SDK=${SDK_VER:-unknown})"
fi

# Dual-API SELinux: lineage-24.0 hardware/xiaomi defines vendor_hal_xiaomi_mlipay; lineage-23.2 uses local hal_mlipay_hwservice
HAS_A17_MLIPAY=0
if [ -n "${TOP_DIR}" ] && [ -f "${TOP_DIR}/hardware/xiaomi/sepolicy/common/public/vendor_hal_xiaomi_mlipay.te" ]; then
    HAS_A17_MLIPAY=1
elif [ "${HW_BRANCH}" = "lineage-24.0" ]; then
    HAS_A17_MLIPAY=1
fi

if [ "$HAS_A17_MLIPAY" -eq 1 ]; then
    cat > "${DT_DIR}/sepolicy/vendor/hal_mlipay.te" <<'MLIEOF'
type hal_mlipay_default, domain;
hal_server_domain(hal_mlipay_default, vendor_hal_xiaomi_mlipay)

type hal_mlipay_default_exec, exec_type, vendor_file_type, file_type;
init_daemon_domain(hal_mlipay_default)

allow hal_mlipay_default same_process_hal_file:file { execute read open getattr map };
allow hal_mlipay_default mitee_client_device:chr_file rw_file_perms;
allow hal_mlipay_default tee_device:chr_file rw_file_perms;
allow hal_mlipay_default ion_device:chr_file rw_file_perms;
binder_call(hal_mlipay_default, servicemanager)
get_prop(hal_mlipay_default, vendor_payment_security_prop);
get_prop(hal_mlipay_default, vendor_default_prop);
MLIEOF
    sed -i '/hal_mlipay_hwservice/d' "${DT_DIR}/sepolicy/vendor/hwservice.te"
    sed -i '/vendor\.xiaomi\.hardware\.mlipay/d' "${DT_DIR}/sepolicy/vendor/hwservice_contexts"
else
    cat > "${DT_DIR}/sepolicy/vendor/hal_mlipay.te" <<'MLIEOF'
type hal_mlipay_default, domain;
type hal_mlipay_default_exec, exec_type, vendor_file_type, file_type;
init_daemon_domain(hal_mlipay_default)

allow hal_mlipay_default same_process_hal_file:file { execute read open getattr map };
allow hal_mlipay_default mitee_client_device:chr_file rw_file_perms;
allow hal_mlipay_default tee_device:chr_file rw_file_perms;
allow hal_mlipay_default ion_device:chr_file rw_file_perms;
binder_call(hal_mlipay_default, servicemanager)
binder_call(hal_mlipay_default, hwservicemanager)
add_hwservice(hal_mlipay_default, hal_mlipay_hwservice);
get_prop(hal_mlipay_default, hwservicemanager_prop);
set_prop(hal_mlipay_default, vendor_payment_security_prop);
get_prop(hal_mlipay_default, vendor_default_prop);
MLIEOF
    if ! grep -q "type hal_mlipay_hwservice" "${DT_DIR}/sepolicy/vendor/hwservice.te"; then
        sed -i '/type hal_mtdservice_hwservice/a type hal_mlipay_hwservice, hwservice_manager_type;' "${DT_DIR}/sepolicy/vendor/hwservice.te"
        sed -i '/typeattribute hal_mtdservice_hwservice xiaomi_hwservice;/a typeattribute hal_mlipay_hwservice xiaomi_hwservice;' "${DT_DIR}/sepolicy/vendor/hwservice.te"
    fi
    if ! grep -q "vendor.xiaomi.hardware.mlipay::IMlipayService" "${DT_DIR}/sepolicy/vendor/hwservice_contexts"; then
        sed -i '/vendor\.xiaomi\.hardware\.mtdservice::IMTService/a vendor.xiaomi.hardware.mlipay::IMlipayService    u:object_r:hal_mlipay_hwservice:s0' "${DT_DIR}/sepolicy/vendor/hwservice_contexts"
    fi
fi

# Manage Project Infinity X multi-word showcase props cleanly in product.prop (Make PROPERTIES strips spaces)
sed -i '/^# Project Infinity X Device Showcase Props$/,/^ro\.infinity\.battery=.*$/d' "${DT_DIR}/product.prop"
if [ "$ROM" = "infinity" ]; then
    cat >> "${DT_DIR}/product.prop" <<'INFPROP'

# Project Infinity X Device Showcase Props
ro.infinity.codename=zircon
ro.infinity.soc=MediaTek Dimensity 7200-Ultra
ro.infinity.camera=200MP + 8MP + 2MP | 16MP
ro.infinity.battery=5000 mAh
INFPROP
fi

# Guard Lineage-only / ROM-specific RRO resources
if [ -n "${TOP_DIR}" ] && [ -d "${TOP_DIR}/packages/apps/Settings/res" ]; then
    if ! grep -rq "config_show_peak_refresh_rate_switch" "${TOP_DIR}/packages/apps/Settings/res"; then
        sed -i '/config_show_peak_refresh_rate_switch/d' "${DT_DIR}/rro_overlays/SettingsResZircon/res/values/config.xml" || true
        echo "[switch_rom] Pruned Lineage-specific config_show_peak_refresh_rate_switch for AOSP Settings compatibility"
    fi
    if grep -rq "build_maintainer_summary" "${TOP_DIR}/packages/apps/Settings/res"; then
        cat > "${DT_DIR}/rro_overlays/SettingsResZircon/res/values/strings.xml" <<'STREOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="build_maintainer_summary" translatable="false">@Thetradergod</string>
</resources>
STREOF
        if grep -rq "build_maintainer_donate_url" "${TOP_DIR}/packages/apps/Settings/res"; then
            sed -i 's|</resources>|    <string name="build_maintainer_donate_url" translatable="false"></string>\n</resources>|' \
                "${DT_DIR}/rro_overlays/SettingsResZircon/res/values/strings.xml"
        fi
        echo "[switch_rom] Configured SettingsResZircon build_maintainer_summary=@Thetradergod"
    else
        rm -f "${DT_DIR}/rro_overlays/SettingsResZircon/res/values/strings.xml"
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

echo "[switch_rom] Active target set to ${PRODUCT_PREFIX}_zircon (profile=${ROM}, branch=${HW_BRANCH}, mlipay_a17=${HAS_A17_MLIPAY})"
