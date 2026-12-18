#
# SPDX-FileCopyrightText: 2026 AOSPA vermeer device tree authors
# SPDX-License-Identifier: Apache-2.0
#

# Platform. device/qcom/common/common.mk (inherited through aospa-target.mk)
# requires TARGET_BOARD_PLATFORM to be set before it is evaluated.
TARGET_BOARD_PLATFORM := kalama
TARGET_KERNEL_VERSION := 5.15

# Generic ramdisk (init_boot) and Virtual A/B with vendor ramdisk.
$(call inherit-product, $(SRC_TARGET_DIR)/product/generic_ramdisk.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/vabc_features.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/launch_with_vendor_ramdisk.mk)

# VABC parameters matching stock OS4.0.2.0.XNKCNXM
# (snapshot_enabled=true, vabc_enabled=true, gz, cow_version 2, factor 4096).
PRODUCT_VIRTUAL_AB_COMPRESSION_METHOD := gz
PRODUCT_VIRTUAL_AB_COMPRESSION_FACTOR := 4096
PRODUCT_VIRTUAL_AB_COW_VERSION := 2

# Dynamic partitions in the stock super partition.
PRODUCT_USE_DYNAMIC_PARTITIONS := true
# TODO: super.img currently needs vendor/odm images from the blobs repo; use
# PRODUCT_BUILD_SUPER_PARTITION := false for system-only bring-up if needed.
PRODUCT_BUILD_SUPER_PARTITION := true

# Shipping API level must stay 34: >34 drops the HIDL framework components
# (hwservicemanager, allocator, memory) that the Android 13 vendor needs.
PRODUCT_SHIPPING_API_LEVEL := 34

# The stock vendor/odm link against VNDK 33; keep the extra VNDK versions
# advertised by the QCOM common configuration.
PRODUCT_EXTRA_VNDK_VERSIONS := 31 32 33 34

# Skip VINTF kernel-config enforcement until the kernel is built from source.
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false

# QTI display extensions. Stock vendor/build.prop sets this too; keep it here
# for when vendor is built from the blobs. If SurfaceFlinger crashes binding
# the QTI display HALs, set it to 0 temporarily for bring-up.
PRODUCT_VENDOR_PROPERTIES += \
    vendor.display.enable_display_extensions=1

# Soong namespaces.
PRODUCT_SOONG_NAMESPACES += \
    $(LOCAL_PATH)

# Device init stub. Stock vendor/ODM rc files provide the hardware services;
# AOSPA-specific services will be added here as bring-up progresses.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/init/init.vermeer.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/init.vermeer.rc

# Proprietary blobs generated from OS4.0.2.0.XNKCNXM. Guarded so the tree
# parses before vendor/xiaomi/vermeer exists.
$(call inherit-product-if-exists, vendor/xiaomi/vermeer/vermeer-vendor.mk)

# The stock vendor/ODM manifests are selected by the bootloader-provided
# properties ro.boot.product.vendor.sku=kalama and
# ro.boot.product.hardware.sku=vermeer. Do not drop or override them.
