#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

$(call inherit-product, device/xiaomi/zircon/device.mk)

$(call inherit-product, $(firstword \
    $(wildcard vendor/axion/config/common_full_phone.mk) \
    $(wildcard vendor/lineage/config/common_full_phone.mk)))

WITH_GMS := true
TARGET_FACE_UNLOCK_SUPPORTED := true
AXION_CAMERA_REAR_INFO := 200,8,2
AXION_CAMERA_FRONT_INFO := 16
TARGET_SHIPS_AXION_KERNEL_MODULES := false
TARGET_DISABLES_LIBPERF := false

PRODUCT_PRODUCT_PROPERTIES += \
    persist.sys.axion_maintainer=@Thetradergod \
    persist.sys.axion_processor_info=MediaTek_Dimensity_7200-Ultra

PRODUCT_DEVICE := zircon
PRODUCT_NAME := lineage_zircon
PRODUCT_BRAND := Redmi
PRODUCT_MODEL := Redmi Note 13 Pro+ 5G
PRODUCT_MANUFACTURER := Xiaomi

PRODUCT_GMS_CLIENTID_BASE := android-xiaomi

PRODUCT_BUILD_PROP_OVERRIDES += \
    BuildDesc="missi-user 16 BP2A.250605.031.A3 OS3.0.302.0.WNOMIXM release-keys" \
    BuildFingerprint=Xiaomi/missi/missi:16/BP2A.250605.031.A3/OS3.0.302.0.WNOMIXM:user/release-keys
