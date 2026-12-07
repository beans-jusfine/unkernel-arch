# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2026 Pooya Parsa <pooya@pi0.io>
# Pinned inputs for the Fedora AArch64 guest.
# Linux Containers publishes reproducible Fedora rootfs snapshots built
# from Fedora's repositories; pin both the dated image and its SHA-256.
FEDORA_VERSION=45
FEDORA_SNAPSHOT=20261130_20:33
FEDORA_TARBALL_NAME="fedora-45-aarch64-$FEDORA_SNAPSHOT-rootfs.tar.xz"
FEDORA_URL="https://images.linuxcontainers.org/images/fedora/45/arm64/default/$FEDORA_SNAPSHOT/rootfs.tar.xz"
FEDORA_SHA256=
FEDORA_SHA256SUMS_URL="https://images.linuxcontainers.org/images/fedora/45/arm64/default/$FEDORA_SNAPSHOT/SHA256SUMS"

# Shared Wayland relay used by the kw layer.
WLANDR_VERSION=v0.1.0-261125-0023837
WLANDR_TARBALL="wlandr-link-$WLANDR_VERSION-linux-arm64.tar.gz"
WLANDR_URL="https://github.com/pithings/wland/releases/download/$WLANDR_VERSION/wlandr-link-linux-arm64.tar.gz"
WLANDR_SHA256=135b4cc69996a9ee443ceda8b7122c2d9ede9101ef38c8db61a94775636baadd

# xwayland-satellite from Fedora's aarch64 build, installed outside RPM
# so the guest's rootfs package manager remains independent of the relay.
XWS_VERSION=0.8.3-1.fc43
XWS_RPM="xwayland-satellite-$XWS_VERSION.aarch64.rpm"
XWS_URL="https://ftp2.gwdg.de/pub/linux/fedora/linux/updates/43/Everything/aarch64/Packages/x/$XWS_RPM"
XWS_SHA256=e721c1efd1dee42f25763c3a132fc8d063cc3ae41c9ad6208683b30a19efb986
