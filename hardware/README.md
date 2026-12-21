# hardware (vermeer)

Minimal Xiaomi hardware code (formerly the separate `hardware_xiaomi` repo, merged into the device tree) for the vermeer (Redmi K70 / POCO F6 Pro, SM8550) AOSPA 17 port.

- `interfaces/`: HIDL definitions for clients of the stock vendor services (`vendor.xiaomi.hardware.*`),
  imported from LineageOS `android_hardware_xiaomi` with the original authorship.
- `fodbridge/`: `XiaomiFodBridge`, a platform-signed system app that feeds fingerprint state to the stock
  `mfp-daemon` (under-display sensor) and wakes the display for screen-off unlock.

Licensed under Apache-2.0 (see `LICENSE`; files carry SPDX headers).
