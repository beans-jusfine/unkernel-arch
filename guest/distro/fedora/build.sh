#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2026 Pooya Parsa <pooya@pi0.io>
# Fedora 45 AArch64 root image for Unkernel. The host supplies the kernel,
# PID 1 runtime and Wayland integration; Fedora supplies the userspace and dnf.
set -euo pipefail

. "$(dirname "$0")/../../lib/env.sh"
. "$guest/lib/stage.sh"
. "$guest/lib/image.sh"
. "$guest/distro/fedora/pins.sh"
# The rootfs checksum is resolved from the snapshot manifest below.
FEDORA_SHA256="${FEDORA_SHA256:-}"
umask 022
here="$guest/distro/fedora"

FEDORA_TARBALL="${FEDORA_TARBALL:-$dl/$FEDORA_TARBALL_NAME}"
mkdir -p "$dl" "$distro_out"
FEDORA_SUMS="$dl/fedora-$FEDORA_VERSION-$FEDORA_SNAPSHOT-SHA256SUMS"
curl -fL --retry 3 -o "$FEDORA_SUMS.part" "$FEDORA_SHA256SUMS_URL"
mv "$FEDORA_SUMS.part" "$FEDORA_SUMS"
FEDORA_SHA256="$(awk '$2 == "rootfs.tar.xz" {print $1}' "$FEDORA_SUMS")"
[ -n "$FEDORA_SHA256" ] || {
	echo "fedora: rootfs.tar.xz checksum missing from $FEDORA_SHA256SUMS_URL" >&2
	exit 1
}
echo "fedora: downloading pinned rootfs snapshot $FEDORA_SNAPSHOT"
fetch_verified "$FEDORA_URL" "$FEDORA_TARBALL" "$FEDORA_SHA256"

stage="$distro_out/fedora-root"
rm -rf "$stage"
mkdir -p "$stage"
# Fedora's pinned Linux Containers rootfs is an xz-compressed tar. Keep
# the original archive for reproducible image IDs and metadata.
tar -xJf "$FEDORA_TARBALL" -C "$stage" --no-same-owner
chmod -R u+rwX "$stage"
mkdir -p "$stage/usr/lib" "$stage/usr/local/sbin" "$stage/usr/lib/kw"
echo fedora > "$stage/usr/lib/kw-distro"

# Seed account databases only if the upstream rootfs omitted one.
[ -f "$stage/etc/passwd" ] || printf 'root:x:0:0:root:/root:/bin/bash\n' > "$stage/etc/passwd"
[ -f "$stage/etc/group" ] || printf 'root:x:0:\n' > "$stage/etc/group"
[ -f "$stage/etc/shadow" ] || printf 'root:*:19000:0:99999:7:::\n' > "$stage/etc/shadow"
[ -f "$stage/etc/gshadow" ] || printf 'root:!::\n' > "$stage/etc/gshadow"

# Remove a pre-existing uid/gid 1000 account so the guest always logs in as
# the same user. Fedora container images commonly have no regular user.
for f in passwd shadow gshadow; do
	[ ! -f "$stage/etc/$f" ] || sed -i '/^user:/d' "$stage/etc/$f"
done
for f in passwd group gshadow; do
	awk -F: 'BEGIN{OFS=":"} $1 != "user" && $3 != 1000 {print}' "$stage/etc/$f" > "$stage/etc/$f.kw"
	mv "$stage/etc/$f.kw" "$stage/etc/$f"
done
rm -rf "$stage/home/user"

# Groups used by the shared terminal and desktop runtime.
next_gid=$(awk -F: 'BEGIN{m=1000} $3>m{m=$3} END{print m+1}' "$stage/etc/group")
for g in wheel audio video input users; do
	if ! grep -q "^$g:" "$stage/etc/group"; then
		echo "$g:x:$next_gid:" >> "$stage/etc/group"
		next_gid=$((next_gid + 1))
	fi
done

# The image needs Fedora's own sudo package. Fail loudly rather than ship
# an image where sudo silently does not work; the pinned rootfs includes it.
[ -x "$stage/usr/bin/sudo" ] || {
	echo "fedora: sudo is missing from the pinned Fedora rootfs; add it to the rootfs before image assembly" >&2
	exit 1
}
install_tree "$here/rootfs" "$stage"
chmod 440 "$stage/etc/sudoers.d/kw-user"
chmod 4755 "$stage/usr/bin/sudo"

# Replace systemd as PID 1 with the same small Unkernel init used by Arch.
rm -f "$stage/usr/sbin/init"
ln -s /usr/local/sbin/kw-init "$stage/usr/sbin/init"
ln -sfn /usr/local/sbin/kw-init "$stage/usr/bin/init"
chmod 755 "$stage/usr/local/sbin/kw-init"

install_user "$stage" /bin/bash wheel audio video input users
cat >> "$stage/home/user/.bashrc" <<'EOF'
# NERO: keep the terminal prompt distro-neutral.
PS1='\\[\\033[36m\\]\\w \\[\\033[35m\\]⇒\\[\\033[0m\\] '
EOF
install_readme "$stage" fedora NAME="Fedora Linux" USERLAND="glibc, GNU coreutils, bash, dnf" PKG="sudo dnf install" MIRROR="Fedora's official repositories" AUTO=0 DISTRO=fedora REPO=https://github.com/beans-jusfine/unkernel-arch

echo unkernel > "$stage/etc/hostname"
printf '127.0.0.1\tlocalhost\n127.0.1.1\tunkernel\n::1\tlocalhost ip6-localhost ip6-loopback\n' > "$stage/etc/hosts"
install_common "$stage"
touch "$stage/etc/securetty"
echo hvc0 >> "$stage/etc/securetty"

# Wayland relay and Xwayland bridge are image-local, just as on Debian/Arch.
fetch_verified "$WLANDR_URL" "$dl/$WLANDR_TARBALL" "$WLANDR_SHA256"
tar -xzf "$dl/$WLANDR_TARBALL" -O wlandr > "$stage/usr/lib/kw/wlandr"
chmod 755 "$stage/usr/lib/kw/wlandr"
fetch_verified "$XWS_URL" "$dl/$XWS_RPM" "$XWS_SHA256"
python3 -I "$guest/distro/debian/tools/rpmfile.py" "$dl/$XWS_RPM" ./usr/bin/xwayland-satellite > "$stage/usr/lib/kw/xwayland-satellite"
chmod 755 "$stage/usr/lib/kw/xwayland-satellite"

# Fedora's container image is not a VM: remove the systemd init symlinks
# and disable service startup policy while retaining dnf and its RPM database.
rm -rf "$stage/boot" "$stage/usr/share/man" "$stage/usr/share/doc" "$stage/usr/share/info"
find "$stage/usr/share/locale" -mindepth 1 -maxdepth 1 \
	! -name en_US ! -name C -exec rm -rf {} + 2>/dev/null || true

distro_images fedora "$stage" "$FEDORA_TARBALL" "fedora-$FEDORA_VERSION" \
	"${user_owner[@]}" --owner usr/bin/sudo=0:0 --mode usr/bin/sudo=4755
