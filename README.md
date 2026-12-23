# Device Tree for Xiaomi Redmi Note 13 Pro+ 5G (`zircon` / MT6886)

Production-tested AOSP / LineageOS (`lineage-23.2` Android 16 QPR2 & `lineage-24.0` Android 17) device configuration for **Redmi Note 13 Pro+ 5G (`zircon`)** — patched and verified end-to-end on bare-metal build nodes (**ServerHive**) for **Lunaris OS**, **ResurrectedRemixOS**, **RisingOS Revived**, **LineageOS**, **crDroid**, **Infinity-X**, and **Evolution-X**.

## Repositories
- **Device Tree:** https://github.com/pranshupal9897/android_device_xiaomi_zircon
- **MiuiCamera Tree:** https://github.com/pranshupal9897/android_device_xiaomi_zircon-miuicamera
- **Patched Kernel Modules (`mt6886`):** https://github.com/pranshupal9897/kernel_xiaomi_zircon-modules
- **Kernel Source:** https://github.com/zircon-dev/kernel_xiaomi_zircon (`5.15` + `zircon.config`)

## Critical Bare-Metal Build & Runtime Fixes Included
1. **A16 QPR2 / A17 Makefile & Config Compat (`device.mk`):**
   - Guarded/updated deprecated AOSP makefiles (`virtual_ab_ota/v3.mk`, `launch_with_vendor_ramdisk.mk`, `gsi_keys.mk`, `audio_policy_configuration_7_0.mk`) and removed invalid `android.hardware.verifiedboot.xml` permission entry.
   - Removed duplicate `hardware/lineage/compat` entry from `local_manifests/zircon.xml` (uses the ROM manifest's own `compat`).
2. **Adaptive `extract-files.py` & `proprietary-files.txt` (`1,601/1,601` ELF checks passing):**
   - Fixed `_detect_graphics_common_ndk` regex (`\bversion:\s*"(\d+)"`) so A16 QPR2 / A17 resolve cleanly to `android.hardware.graphics.common-V7-ndk.so` without misreading `min_sdk_version: "29"`.
   - Fixed 32-bit `libformatter-mtk.so` -> `libformatter.so` mapping and added 12 missing MediaTek HAL/codec dependencies to `proprietary-files.txt`.
   - Added `;MODULE_SUFFIX=-vendor` to 32/64-bit `libarmnn.so` and commented out `android.frameworks.displayservice@1.0.so`, `libstagefright_softomx_plugin.so`, and `libvpx.so` (avoiding Soong/Kati duplicate module collisions across 98k+ build rules).
   - Extended 32-bit `arm` blob fixups alongside `arm64`:
     - `libbase_shim.so` added to 32-bit `vendor/lib/libnvram.so`, `odm/lib/tms-utils.so`, `odm/lib/nfc_nci.thn31nfc.tms.so`, `odm/lib/nfc_nci.nqx.default.hw.so`.
     - `libui_shim.so` + `libtinyxml2-v34.so` added to 32-bit `odm/lib/hw/vendor.xiaomi.sensor.citsensorservice@2.0-impl.so`.
     - `AHardwareBuffer_*` symbol versions cleared on 32-bit `vendor/lib/libneuralnetworks_sl_driver_mtk_prebuilt.so`.
     - `libstagefright_foundation.so` -> `libstagefright_foundation-v33.so` added on 32-bit `libcodec2_mtk_c2store.so` and `libcodec2_vpp_*_plugin.so`.
     - Tagged `;DISABLE_CHECKELF` on `vendor/lib/libhevce_sb.ca7.android.so`, `vendor/lib/libthha.so`, and `vendor/lib/libvcodec_oal.so` (NDK private `@LIBC_PRIVATE` ABI symbols).
3. **Kernel 5.15 & External Modules (`BoardConfig.mk` + `kernel_xiaomi_zircon-modules`):**
   - Replaced all 20 hardcoded `vendor/mediatek/kernel_modules` references with `zircon-modules` paths in `kernel_xiaomi_zircon-modules`.
   - Trimmed `gpu/Makefile` to `mt6886` (`mali-r38p1`) and enabled `gpu` module target in `BoardConfig.mk` (`mali_kbase_mt6886.ko`, `mali_mgm_mt6886.ko`, `mali_prot_alloc_mt6886.ko`).
   - Removed `fpsgo_cus` & `msync2_frd_cus` from `BoardConfig.mk` (`CONFIG_MTK_FPSGO_V3` is disabled in `lineage_mgk.config`).
   - Full kernel + DTBs + `169/169` `modules.load` + `181/181` recovery + `186/186` `vendor_dlkm` kernel modules verified compiling cleanly.
4. **System/Product Props, Bootanimation & SELinux:**
   - Cleaned 35 overlapping AOSP `pm.dexopt.*` / `dalvik.vm.*` entries from `system.prop` and `dalvik.vm.ps-min-first-save-ms` from `product.prop` so `post_process_props` never conflicts across Lunaris/RR/RisingOS.
   - Shortened `vendor.camera.aux.packagelist` to `64` bytes (`com.android.camera,org.lineageos.aperture,com.xiaomi.cameratest`), fixing Android's `<=91` byte sysprop limit.
   - Commented invalid CIL domain `hal_client_domain(platform_app_36, hal_mtk_bgs)` in `sepolicy/vendor/mtk_hal_camera.te`.
   - Added `TARGET_BOOT_ANIMATION_RES := 1080` in `rom_profiles/lunaris.mk`.
5. **Required ROM Tree Patch (`patches/0001-vendor-clean_headers-zircon-uapi.patch`):**
   - Removes colliding `asm/` and `linux/swab.h` kernel headers exported into 32-bit `libtinycompress` UAPI includes. Apply inside `vendor/lineage` (or `vendor/rr` / `vendor/rising`):
     ```bash
     git -C vendor/lineage apply ../../device/xiaomi/zircon/patches/0001-vendor-clean_headers-zircon-uapi.patch
     ```

## Quick Build Usage
```bash
# 1. Copy local manifest & sync
mkdir -p .repo/local_manifests
cp device/xiaomi/zircon/local_manifests/zircon.xml .repo/local_manifests/zircon.xml

# 2. Switch profile (lunaris | rr | rising | lineage | crdroid | infinity | evolution)
bash device/xiaomi/zircon/switch_rom.sh lunaris

# 3. Extract stock blobs from dumped OS3.0.303.0 partitions
cd device/xiaomi/zircon && ./extract-files.py ~/zircon_dump/root && cd ../..

# 4. Build (e.g. Lunaris / Lineage / Rising)
source build/envsetup.sh && breakfast zircon && mka bacon
# Note for ResurrectedRemixOS: use lunch instead of breakfast:
# source build/envsetup.sh && source vendor/rr/vars/aosp_target_release && lunch rr_zircon-${aosp_target_release:-cp2a}-userdebug && mka bacon
```
