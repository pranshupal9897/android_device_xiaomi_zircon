# Device Tree for Xiaomi Redmi Note 13 Pro+ 5G (`zircon` / MT6886)

Production-tested **Dual-API** AOSP / LineageOS (`lineage-23.2` Android 16 QPR2 & `lineage-24.0` Android 17 `cp2a`) device configuration for **Redmi Note 13 Pro+ 5G (`zircon`)** — verified end-to-end across **8 builds** on bare-metal build nodes:
- **Android 16 (`lineage-23.2`):** **Lunaris OS `3.14`**, **AxionOS `2.9`**
- **Android 17 (`lineage-24.0`):** **ResurrectedRemixOS `17.0`**, **RisingOS Revived `9`**, **crDroid `13.2`**, **Project Infinity X `4.3`**, **Evolution X `12.5`**, **LineageOS `24.0`**

## Repositories
- **Device Tree:** https://github.com/pranshupal9897/android_device_xiaomi_zircon
- **MiuiCamera Tree:** https://github.com/pranshupal9897/android_device_xiaomi_zircon-miuicamera
- **Patched Kernel Modules (`mt6886`):** https://github.com/pranshupal9897/kernel_xiaomi_zircon-modules
- **Kernel Source:** https://github.com/zircon-dev/kernel_xiaomi_zircon (`5.15` + `lineage_mgk.config` -> `5.15.227-android13-8`)
- **OrangeFox Recovery Tree (`fox_12.1`):** https://github.com/pranshupal9897/orangefox_device_xiaomi_zircon

## Critical Bare-Metal Build & Boot Fixes Included (`Bugs #1–#32`)
1. **Boot & First-Stage Init Parity (`BoardConfig.mk` + `device.mk` + `prebuilt/mt6886.dtb`):**
   - Pinned verified `275,488 B` `prebuilt/mt6886.dtb` (`BOARD_PREBUILT_DTBIMAGE_DIR := $(DEVICE_PATH)/prebuilt`) alongside exact v4 offsets (`BOARD_KERNEL_PAGESIZE := 4096`, `base=0x3fff8000`, `ramdisk_offset=0x26f08000` / `0x66f00000`, `tags_offset=0x07c88000` / `0x47c80000`, `BOARD_MKBOOTIMG_INIT_ARGS += --header_version 4`).
   - Staged `$(LOCAL_PATH)/rootdir/etc/fstab.mt6886` directly into `$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/fstab.mt6886` so `init` first-stage mount & early encryption always succeed.
   - Unique AVB rollback index locations `1..5` (`vbmeta`..`vbmeta_vendor`) and `BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/dtbo.img`.
2. **Dual-API Wi-Fi & SELinux (`BoardConfig.mk` + `device.mk` + `switch_rom.sh`):**
   - Auto-selects `BOARD_WLAN_DEVICE := MediaTek` on `lineage-24.0` (A17, where `hardware/mediatek/wlan/wifi_hal` is present) vs `WIFI_MULTIPLE_VENDOR_HALS := true` + `libwifi-hal-wrapper` on `lineage-23.2` (A16), always bundling `android.hardware.wifi-service`, `hostapd`, and `wpa_supplicant`.
   - Auto-switches `sepolicy/vendor/hal_mlipay.te`, `hwservice.te`, and `hwservice_contexts` between `vendor_hal_xiaomi_mlipay` (A17 `lineage-24.0`) and `hal_mlipay_hwservice` (A16 `lineage-23.2`).
   - Auto-selects `TARGET_KERNEL_CLANG_VERSION := r563880c` only when that Clang toolchain exists in `prebuilts/clang`, and auto-guards `RemoteButtons` / Lineage-only RRO resources (`config_show_peak_refresh_rate_switch`, `doze_proximity_sensor_supported`, `build_maintainer_summary`).
3. **A16 QPR2 / A17 Makefile, `extract-files.py`, & `proprietary-files.txt` (`1,601/1,601` ELF checks):**
   - Auto-toggles MediaTek HIDL/AIDL libs built from source on `lineage-24.0` vs prebuilt on `lineage-23.2` plus `android.frameworks.displayservice@1.0.so` prebuilt on A17.
   - Adaptive `_detect_graphics_common_ndk`, 32-bit `arm` shims (`libbase_shim`, `libui_shim`, `libtinyxml2-v34`, `libstagefright_foundation-v33`), `libarmnn.so;MODULE_SUFFIX=-vendor`, and `;DISABLE_CHECKELF` on NDK-private blobs.
4. **Hardware Showcase Props, Kernel 5.15 & External Modules (`kernel_xiaomi_zircon-modules`):**
   - Adds `ro.soc.manufacturer=MediaTek` & `ro.soc.model=Dimensity 7200-Ultra` (`vendor.prop`) + `ro.product.marketname=Redmi Note 13 Pro+ 5G` (`product.prop`), plus per-ROM profiles under `rom_profiles/` (`axion`, `crdroid`, `evolution`, `infinity`, `lineage`, `lunaris`, `rising`, `rr`).
   - Patched `kernel_xiaomi_zircon-modules` (`zircon-modules` paths + `mt6886` `mali-r38p1` GPU), full `169` Stage-1 / `181` recovery / `186` `vendor_dlkm` kernel modules, and `<=91`-byte `vendor.camera.aux.packagelist`.
5. **Required ROM Tree Patch (`patches/0001-vendor-clean_headers-zircon-uapi.patch`):**
   - Removes colliding `asm/` and `linux/swab.h` kernel headers exported into 32-bit `libtinycompress` UAPI includes:
     ```bash
     git -C vendor/lineage apply ../../device/xiaomi/zircon/patches/0001-vendor-clean_headers-zircon-uapi.patch
     ```

## Quick Build Usage
```bash
# 1. Copy local manifest & sync
mkdir -p .repo/local_manifests
cp device/xiaomi/zircon/local_manifests/zircon.xml .repo/local_manifests/zircon.xml

# 2. Switch profile (lunaris | axion | lineage | rr | rising | crdroid | infinity | evolution)
bash device/xiaomi/zircon/switch_rom.sh evolution

# 3. Extract stock blobs from dumped OS3.0.303.0 partitions (+ zircon-miuicamera)
cd device/xiaomi/zircon && ./extract-files.py ~/zircon_dump/root && cd ../..
cd device/xiaomi/zircon-miuicamera && ./extract-files.py ~/zircon_dump/root && cd ../..

# 4. Build
# Lineage / Lunaris / Axion / Rising / crDroid 13:
source build/envsetup.sh && lunch lineage_zircon-cp2a-userdebug && mka bacon
# Evolution X (CNB):
source build/envsetup.sh && lunch lineage_zircon-cp2a-userdebug && mka evolution
# Project Infinity X:
source build/envsetup.sh && lunch infinity_zircon-userdebug && mka bacon
# ResurrectedRemixOS:
source build/envsetup.sh && source vendor/rr/vars/aosp_target_release && lunch rr_zircon-${aosp_target_release:-cp2a}-userdebug && mka bacon
```
