#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

$(call inherit-product, device/xiaomi/zircon/device.mk)

$(call inherit-product, $(firstword \
    $(wildcard vendor/lineage/config/common_full_phone.mk) \
    $(wildcard vendor/aosp/config/common_full_phone.mk)))

WITH_GMS ?= true
TARGET_ENABLE_BLUR := true
TARGET_LOW_END_BLUR := false
TARGET_OPTIMIZED_DEXOPT := true
TARGET_FACE_UNLOCK_SUPPORTED := true
TARGET_SUPPORTED_REFRESH_RATES := 60,90,120
SURFACE_FLINGER_BOOST := true
HBM_SUPPORTED ?= false

PRODUCT_PRODUCT_PROPERTIES += \
    ro.lunaris.maintainer=@Thetradergod

PRODUCT_DEVICE := zircon
PRODUCT_NAME := lineage_zircon
PRODUCT_BRAND := Redmi
PRODUCT_MODEL := Redmi Note 13 Pro+ 5G
PRODUCT_MANUFACTURER := Xiaomi

PRODUCT_GMS_CLIENTID_BASE := android-xiaomi

PRODUCT_BUILD_PROP_OVERRIDES += \
    BuildDesc="missi-user 16 BP2A.250605.031.A3 OS3.0.302.0.WNOMIXM release-keys" \
    BuildFingerprint=Xiaomi/missi/missi:16/BP2A.250605.031.A3/OS3.0.302.0.WNOMIXM:user/release-keys
