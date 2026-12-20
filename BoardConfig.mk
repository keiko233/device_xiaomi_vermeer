#
# SPDX-FileCopyrightText: 2026 AOSPA vermeer device tree authors
# SPDX-License-Identifier: Apache-2.0
#

DEVICE_PATH := device/xiaomi/vermeer

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a-dotprod
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := kryo

# 32-bit secondary arch: the stock OS4 vendor/ODM are zygote64_32 and ship
# 32-bit services (see the 64+32 note in README.md).
TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-2a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := cortex-a75

# Platform
TARGET_BOARD_PLATFORM := kalama
TARGET_BOOTLOADER_BOARD_NAME := kalama
TARGET_NO_BOOTLOADER := true
TARGET_KERNEL_VERSION := 5.15
BOARD_USES_QCOM_HARDWARE := true
TARGET_SCREEN_DENSITY := 530

# SELinux: vendor and odm stay stock for the bring-up, and the phone compiles
# its policy at boot from the stock vendor_sepolicy.cil/odm_sepolicy.cil. The
# QCOM vendor policy of this tree (device/qcom/sepolicy_vndr and the vendor
# dirs of device/qcom/common/sepolicy) is never shipped, yet the build checks
# our system_ext policy against it, and it grants the generic hal_* attributes
# vendor-only types (hal_vibrator -> sysfs_leds, vendor_soc_id_prop), which
# no coredomain HAL server may have. Exclude the QCOM policy here (this also
# covers the second BoardConfigQcom.mk include from BoardConfigAOSPA.mk) and
# re-add only its system_ext/product parts below, verbatim from
# device/qcom/sepolicy_vndr/SEPolicy.mk and device/qcom/common/sepolicy/SEPolicy.mk.
# The stock vendor/odm combination is checked by
# tools/checks/split-sepolicy-compile.sh. Revert once vendor is built from
# vendor/xiaomi/vermeer.
TARGET_EXCLUDE_QCOM_SEPOLICY := true
# Same for AOSPA's vendor policy (added by aospa-target.mk), which covers
# AOSPA vendor HALs we do not ship and references the QCOM vendor types.
BOARD_VENDOR_SEPOLICY_DIRS := $(filter-out vendor/aospa/sepolicy/vendor,$(BOARD_VENDOR_SEPOLICY_DIRS))

# QCOM common board configuration (AV, display, ...)
include device/qcom/common/BoardConfigQcom.mk

BOARD_SYSTEM_EXT_SEPOLICY_PREBUILT_DIRS := device/qcom/sepolicy/generic
BOARD_PRODUCT_SEPOLICY_PREBUILT_DIRS := device/qcom/sepolicy/generic/product
SYS_ATTR_PROJECT_PATH := $(TOP)/device/qcom/sepolicy/generic/public/attribute
SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS += \
    device/qcom/sepolicy/generic/public \
    device/qcom/sepolicy/generic/public/attribute \
    device/qcom/common/sepolicy/common/public
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += \
    device/qcom/sepolicy/generic/private \
    device/qcom/common/sepolicy/common/private \
    device/qcom/common/sepolicy/generic/private
ifneq (,$(filter userdebug eng, $(TARGET_BUILD_VARIANT)))
SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS += device/qcom/common/sepolicy/qva/vendor/test
endif
ifneq ($(AOSPA_BUILD),)
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += \
    device/qcom/common/sepolicy/aospa/private \
    device/qcom/common/sepolicy/pixel/private
endif
PRODUCT_PUBLIC_SEPOLICY_DIRS += device/qcom/sepolicy/generic/product/public
PRODUCT_PRIVATE_SEPOLICY_DIRS += device/qcom/sepolicy/generic/product/private

# Build system
# CLO core-utils' AndroidBoardCommon.mk (included by device/qcom/common for
# every QCOM board) and AOSPA's mkdir modules in device/qcom/common/Android.bp
# both define the vendor mount point rules (firmware_mnt, bt_firmware, dsp).
# A17 kati treats duplicate rules as errors unless this is set.
BUILD_BROKEN_DUP_RULES := true

# Dynamic partitions and A/B
AB_OTA_UPDATER := true

AB_OTA_PARTITIONS := \
    boot \
    dtbo \
    init_boot \
    odm \
    product \
    recovery \
    system \
    system_dlkm \
    system_ext \
    vbmeta \
    vbmeta_system \
    vendor \
    vendor_boot \
    vendor_dlkm

# Partition sizes from the CN OS4.0.2.0.XNKCNXM payload manifest.
BOARD_BOOTIMAGE_PARTITION_SIZE := 100663296
BOARD_INIT_BOOT_IMAGE_PARTITION_SIZE := 8388608
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 100663296
BOARD_DTBOIMG_PARTITION_SIZE := 16777216
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 104857600
BOARD_FLASH_BLOCK_SIZE := 262144

BOARD_USES_METADATA_PARTITION := true

# super is 9 GiB on stock (lpdump); qti_dynamic_partitions max is 10 MiB less.
BOARD_SUPER_PARTITION_SIZE := 9663676416
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 9653190656
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := \
    odm \
    product \
    system \
    system_dlkm \
    system_ext \
    vendor \
    vendor_dlkm
# Stock qti_dynamic_partitions also contains mi_product and mi_ext. AOSPA does
# not build those Xiaomi-specific partitions; add them here only if that
# decision changes (see docs/topics/02-partitions-boot-avb.md section 8).

# Boot images
BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_PAGESIZE := 4096
BOARD_BOOT_HEADER_VERSION := 4
BOARD_INIT_BOOT_HEADER_VERSION := 4
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_INIT_ARGS += --header_version $(BOARD_INIT_BOOT_HEADER_VERSION)

BOARD_USES_GENERIC_KERNEL_IMAGE := true
BOARD_KERNEL_IMAGE_NAME := Image
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true
BOARD_RAMDISK_USE_LZ4 := true

# Stock vendor_cmdline. The swinfo/mtdoops fingerprints currently keep the
# stock vendor identity; revisit once the AOSPA kernel/vendor are built.
BOARD_KERNEL_CMDLINE := \
    video=vfb:640x400,bpp=32,memsize=3072000 \
    disable_dma32=on \
    swinfo.fingerprint=vermeer:13/OS4.0.2.0.XNKCNXM:user \
    mtdoops.fingerprint=vermeer:13/OS4.0.2.0.XNKCNXM:user \
    bootconfig

# Stock vendor_boot bootconfig. ro.boot.product.vendor.sku=kalama and
# ro.boot.product.hardware.sku=vermeer come from the bootloader (not from
# this file on stock); they must be preserved for VINTF manifest selection.
BOARD_BOOTCONFIG := \
    androidboot.hardware=qcom \
    androidboot.memcg=1 \
    androidboot.usbcontroller=a600000.dwc3 \
    androidboot.console=ttyMSM0

# Filesystem
# Stock dynamic images are EROFS and the stock fstab.qcom supports erofs.
TARGET_USERIMAGES_USE_EXT4 := true
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
# TODO(blobs): add BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE, BOARD_ODMIMAGE_FILE_SYSTEM_TYPE,
# BOARD_VENDOR_DLKMIMAGE_FILE_SYSTEM_TYPE and BOARD_SYSTEM_DLKMIMAGE_FILE_SYSTEM_TYPE
# (erofs) together with the vendor/xiaomi/vermeer blob integration.

TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
# TODO(blobs): set TARGET_COPY_OUT_ODM := odm, TARGET_COPY_OUT_SYSTEM_DLKM :=
# system_dlkm and TARGET_COPY_OUT_VENDOR_DLKM := vendor_dlkm together with the
# matching BOARD_*IMAGE_FILE_SYSTEM_TYPE := erofs once those images are built.

# ---------------------------------------------------------------------------
# Kernel (TODO)
# ---------------------------------------------------------------------------
# The Lineage-derived kernel trio is staged at
#   staging/kernel/kernel_xiaomi_sm8550{,-modules,-devicetrees}
# and must be linked into the AOSP tree as
#   kernel/xiaomi/sm8550{,-modules,-devicetrees}
# because the devicetree symlink and external module Makefiles rely on that
# layout. AOSPA has no vendor/lineage kernel.mk, so the kernel build
# integration (config merge, 24 external module dirs, merge_dtbs.py,
# depmod/load lists) is still to be ported.
#
# TARGET_KERNEL_SOURCE := kernel/xiaomi/sm8550
# TARGET_KERNEL_CONFIG := \
#     gki_defconfig \
#     vendor/kalama_GKI.config \
#     vendor/$(PRODUCT_DEVICE)_GKI.config
# TARGET_KERNEL_EXT_MODULE_ROOT := kernel/xiaomi/sm8550-modules
# TARGET_KERNEL_EXT_MODULES := \
#     qcom/opensource/mmrm-driver \
#     qcom/opensource/mm-drivers/hw_fence \
#     qcom/opensource/mm-drivers/msm_ext_display \
#     qcom/opensource/mm-drivers/sync_fence \
#     qcom/opensource/audio-kernel \
#     qcom/opensource/camera-kernel \
#     qcom/opensource/dataipa/drivers/platform/msm \
#     qcom/opensource/datarmnet/core \
#     qcom/opensource/datarmnet-ext/aps \
#     qcom/opensource/datarmnet-ext/offload \
#     qcom/opensource/datarmnet-ext/shs \
#     qcom/opensource/datarmnet-ext/perf \
#     qcom/opensource/datarmnet-ext/perf_tether \
#     qcom/opensource/datarmnet-ext/sch \
#     qcom/opensource/datarmnet-ext/wlan \
#     qcom/opensource/securemsm-kernel \
#     qcom/opensource/display-drivers/msm \
#     qcom/opensource/eva-kernel \
#     qcom/opensource/video-driver \
#     qcom/opensource/graphics-kernel \
#     qcom/opensource/wlan/platform \
#     qcom/opensource/wlan/qcacld-3.0/.kiwi_v2 \
#     qcom/opensource/bt-kernel \
#     nxp/opensource/driver
# BOARD_USES_QCOM_MERGE_DTBS_SCRIPT := true
# TARGET_NEEDS_DTBOIMAGE := true
#
# Prebuilt kernel fallback (use if the source build is not ready):
# TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/Image
#
# Module load lists (contents must come from the AOSPA kernel build):
# BOARD_VENDOR_RAMDISK_KERNEL_MODULES_LOAD := $(strip $(shell cat $(DEVICE_PATH)/modules.load.first_stage))
# BOARD_VENDOR_RAMDISK_RECOVERY_KERNEL_MODULES_LOAD := $(strip $(shell cat $(DEVICE_PATH)/modules.load.recovery))
# BOARD_VENDOR_KERNEL_MODULES_LOAD := $(strip $(shell cat $(DEVICE_PATH)/modules.load.vendor_dlkm))

# ---------------------------------------------------------------------------
# Verified boot / AVB
# ---------------------------------------------------------------------------
BOARD_AVB_ENABLE := true
BOARD_AVB_ALGORITHM := SHA256_RSA2048

# Bring-up test key. Generated with openssl and never committed; the
# workspace keeps it in work/keys/ and exposes it to the build tree through
# the local, untracked link vermeer-local/keys -> /home/keiko/vermeer/work/keys.
# The path must be relative to the source root: A17 fsgen creates a filegroup
# in the key's directory and rejects paths outside the tree. Override
# VERMEER_AVB_KEY for final builds.
VERMEER_AVB_KEY ?= vermeer-local/keys/vermeer_avb_rsa2048.pem
ifeq ($(wildcard $(VERMEER_AVB_KEY)),)
$(warning vermeer: $(VERMEER_AVB_KEY) not found, signing with the AOSP AVB test key)
VERMEER_AVB_KEY := external/avb/test/data/testkey_rsa2048.pem
endif
BOARD_AVB_KEY_PATH := $(VERMEER_AVB_KEY)
BOARD_AVB_ROLLBACK_INDEX := 0

# Chained partition layout matching stock (recovery at location 1,
# vbmeta_system at location 2).
BOARD_AVB_VBMETA_SYSTEM := product system system_ext
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA2048
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := $(BOARD_AVB_KEY_PATH)
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := 1793491200
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 2

BOARD_AVB_RECOVERY_ALGORITHM := SHA256_RSA2048
BOARD_AVB_RECOVERY_KEY_PATH := $(BOARD_AVB_KEY_PATH)
BOARD_AVB_RECOVERY_ROLLBACK_INDEX := 1
BOARD_AVB_RECOVERY_ROLLBACK_INDEX_LOCATION := 1

# Stock hashtree descriptors use SHA-256.
BOARD_AVB_SYSTEM_ADD_HASHTREE_FOOTER_ARGS += --hash_algorithm sha256
BOARD_AVB_PRODUCT_ADD_HASHTREE_FOOTER_ARGS += --hash_algorithm sha256
BOARD_AVB_SYSTEM_EXT_ADD_HASHTREE_FOOTER_ARGS += --hash_algorithm sha256

# First bring-up on the unlocked bootloader: disable hashtree and
# verification in the top-level vbmeta. Remove for a final enforcing build.
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3

# ---------------------------------------------------------------------------
# VINTF
# ---------------------------------------------------------------------------
# QCOM DFCM is added by device/qcom/common/common.mk. Append the fragment for
# the 51 proprietary vendor/ODM HAL instances not covered by it.
# DEVICE_MANIFEST_FILE is intentionally not set: stock vendor/ODM are kept.
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE += \
    $(DEVICE_PATH)/vintf/vermeer_framework_compatibility_matrix.xml

# SELinux: system_ext policy for the device's own system-side services. The
# stock vendor/ODM policy is kept; vendor types cannot be referenced here.
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/private

# Vendor shipping API level matches stock ro.board.first_api_level=33.
BOARD_SHIPPING_API_LEVEL := 33

# OTA
TARGET_OTA_ASSERT_DEVICE := vermeer

# Proprietary vendor board configuration (guarded until the blobs repo exists).
-include vendor/xiaomi/vermeer/BoardConfigVendor.mk
