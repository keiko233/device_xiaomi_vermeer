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
# First bring-up flashes our system, system_ext and product on top of the
# stock vendor/odm/vendor_dlkm/system_dlkm/mi_ext logical partitions, so no
# super image is assembled. Set this back to true once vendor and odm are
# built from vendor/xiaomi/vermeer.
PRODUCT_BUILD_SUPER_PARTITION := false

# Kernel. The kernel, DTBs, DTBO and modules are built outside the Android
# build (workspace tools/kernel/build_kernel.sh) and boot/vendor_boot/
# init_boot are assembled offline. device/qcom/common/dlkm/kernel-platform.mk
# consumes a prebuilt artifact tree (Image, System.map, dtbs/dtbo.img,
# vendor_ramdisk/, vendor_dlkm/, system_dlkm/) from KERNEL_PREBUILT_DIR and
# sets TARGET_PREBUILT_KERNEL from it, which keeps the QCOM in-tree kernel
# flow (device/qcom/kernelscripts/kernel_definitions.mk) disabled. The
# artifact repo (workspace staging/device_xiaomi_vermeer-kernel) is not
# mounted yet; when it is, it must not define qti_kernel_headers (that module
# lives in kernel-headers/ here).
KERNEL_PREBUILT_DIR := device/xiaomi/vermeer-kernel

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

# Soong namespaces. The kernel trio lives at kernel/xiaomi/sm8550* (see the
# kernel block in BoardConfig.mk); exporting its namespaces makes the
# techpack UAPI header modules from sm8550-modules (qti_display_kernel_headers,
# qti_audio_kernel_uapi, qti_video_kernel_uapi, ...) visible to the kalama
# HALs in the root namespace. qti_kernel_headers itself comes from
# kernel-headers/ in this tree.
PRODUCT_SOONG_NAMESPACES += \
    $(LOCAL_PATH) \
    kernel/xiaomi/sm8550 \
    kernel/xiaomi/sm8550-modules

# hardware/qcom/display@vauxite-8550 (the branch calcite's kalama.xml
# selects) still has qmaa/Android.bp importing two directories that are not
# Soong namespaces, which A17 Soong rejects. The QMAA (headless) display stack
# is unused here, so keep Soong out of it. Upstream fixed this on the calcite
# display branches: AOSPA/android_hardware_qcom_display@2f6b34ed (calcite-8450)
# and @a70fb459 (calcite-8650); drop this once vauxite-8550 or a calcite-8550
# branch carries it.
PRODUCT_SOURCE_ROOT_DIRS += \
    -hardware/qcom/display/qmaa

# hardware/qcom/gps@vauxite-8550 (b6e91d4, "Convert gnss AIDL makefile to
# blueprint") defines android.hardware.gnss-aidl-{impl,service}-qti and
# *_wearable twins with the same stem and install path. A17 emits install
# rules for every Soong module, so kati fails with "overriding commands for
# target .../vendor/lib64/hw/android.hardware.gnss-aidl-impl-qti.so". The
# GNSS AIDL HAL on vermeer is the stock one (odm/bin/hw and vendor/lib64/hw of
# OS4.0.2.0) and the QTI gps component is not enabled, so keep Soong out of
# the source HAL. Revisit if the QTI gps component is ever enabled.
PRODUCT_SOURCE_ROOT_DIRS += \
    -hardware/qcom/gps/android/aidl-impl

# ADB keys for bring-up (debuggable builds only; A17 drops them for user).
# The stock vendor/build.prop sets ro.adb.secure=1 and overrides our system
# props, so after a data wipe adb stays unauthorized until the key is
# accepted on screen; with a broken display there would be no adb at all.
# Bake the workstation's adb public keys into /product/etc/security/adb_keys.
# Like the AVB key, the file is not committed: it lives in the workspace
# keys/ directory, reached via the untracked vermeer-local/keys link (the
# path must be relative to the source root for Soong).
VERMEER_ADB_KEYS ?= vermeer-local/keys/adb_keys
ifneq ($(wildcard $(VERMEER_ADB_KEYS)),)
PRODUCT_ADB_KEYS := $(VERMEER_ADB_KEYS)
endif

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

# WebView must support both ABIs advertised by this device (see Android.bp),
# and the framework overlay makes that provider the default.
PRODUCT_PACKAGES += \
    VermeerFrameworksOverlay \
    VermeerWebView

# SystemUI: pixel pitch for the UDFPS icon, lock screen indication above the
# sensor, notification icon counts.
PRODUCT_PACKAGES += \
    VermeerSystemUIOverlay

# Doze gestures (lift to check, pocket and hand wave) with the stock Xiaomi
# pickup sensor, which reports 1 when the phone is lifted and 2 when it is
# put down, and the proximity sensor.
PRODUCT_PACKAGES += \
    ParanoidDoze

PRODUCT_SYSTEM_EXT_PROPERTIES += \
    ro.sensor.pickup=xiaomi.sensor.pickup \
    ro.sensor.pickup.lower.value=2 \
    ro.sensor.proximity=true

# POCO F6 Pro branding: default device name and hotspot SSID.
PRODUCT_PACKAGES += \
    VermeerSettingsProviderOverlay \
    VermeerWifiOverlay

# NFC: secure NFC for the vermeer SKU.
PRODUCT_PACKAGES += \
    VermeerNfcOverlay

# Camera app (Aperture, from AOSPA): lens and video configuration for the
# stock camera provider.
PRODUCT_PACKAGES += \
    VermeerApertureOverlay

# DeviceAsWebcam: skip the camera request manager, cam_sync and the two
# unnamed QCOM video nodes when looking for the UVC gadget node.
# ro.usb.uvc.enabled stays unset: the stock HIDL USB gadget HAL (1.1) is
# not known to handle the UVC function yet.
PRODUCT_PACKAGES += \
    VermeerDeviceAsWebcamOverlay

# Settings: UDFPS enrollment ring that fits below the low-mounted sensor.
PRODUCT_PACKAGES += \
    VermeerSettingsOverlay

# Display: brightness/HBM configuration for the built-in panel. The framework
# reads /product before /vendor; the stock vendor ships none.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/display/displayconfig.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/displayconfig/display_id_4630946738963277955.xml

# Vibrator: expose the stock ODM IVibrator/vibratorfeature as IVibrator/default
# (see vibrator/Android.bp).
PRODUCT_PACKAGES += \
    android.hardware.vibrator-service.vermeer-proxy

# Fingerprint (UDFPS): the stock mfp-daemon arms the touch FOD mode and the
# panel local HBM itself, but only after the framework reports the fingerprint
# operation through IXiaomiFingerprint.extCmd(). XiaomiFodBridge
# (device/xiaomi/vermeer/hardware/fodbridge) sends it from the framework's fingerprint state.
PRODUCT_PACKAGES += \
    XiaomiFodBridge
