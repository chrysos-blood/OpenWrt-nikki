#!/bin/sh

# Replace the installed proxy core.
# Download only the selected core package from the installed release,
# install it, point UCI at it, remove the previous core package, and start
# the service. UCI is updated only after the new binary is present.

set -e

CORE="$1"
REPO="${NIKKI_REPO:-chrysos-blood/OpenWrt-nikki}"

usage() {
	echo "usage: switch-core.sh mihomo|prizrak|kroha"
}

case "$CORE" in
	mihomo|prizrak|kroha) ;;
	*)
		usage
		exit 1
		;;
esac

core_package() {
	case "$1" in
		mihomo) echo mihomo-meta ;;
		prizrak) echo prizrak-core ;;
		kroha) echo prizrak-kroha ;;
	esac
}

core_binary() {
	case "$1" in
		mihomo) echo /usr/bin/mihomo ;;
		prizrak) echo /usr/libexec/prizrak-core ;;
		kroha) echo /usr/libexec/prizrak-kroha ;;
	esac
}

installed_app_version() {
	if [ -x /bin/opkg ]; then
		opkg list-installed luci-app-nikki 2>/dev/null | awk '$1 == "luci-app-nikki" { print $3; exit }'
		return
	fi
	apk list --installed luci-app-nikki 2>/dev/null | awk '{
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^[0-9]/) { print $i; exit }
		}
	}'
}

package_installed() {
	if [ -x /bin/opkg ]; then
		opkg list-installed "$1" 2>/dev/null | awk -v n="$1" '$1 == n { found = 1 } END { exit found ? 0 : 1 }'
		return
	fi
	apk info -e "$1" >/dev/null 2>&1
}

remove_package() {
	package_installed "$1" || return 0
	if [ -x /bin/opkg ]; then
		opkg remove "$1"
	else
		apk del "$1"
	fi
}

install_package() {
	if [ -x /bin/opkg ]; then
		opkg install "$1"
	else
		apk add --allow-untrusted "$1"
	fi
}

PKG="$(core_package "$CORE")"
BIN="$(core_binary "$CORE")"
PREV="$(uci -q get nikki.config.core || true)"
[ -n "$PREV" ] || PREV="mihomo"

if [ "$CORE" = "$PREV" ] && [ -x "$BIN" ]; then
	echo "core already installed: $CORE"
	exit 0
fi

. /etc/openwrt_release

arch="$DISTRIB_ARCH"
branch=
case "$DISTRIB_RELEASE" in
	*"24.10"*) branch="openwrt-24.10" ;;
	*"25.12"*) branch="openwrt-25.12" ;;
	*)
		echo "unsupported release: $DISTRIB_RELEASE"
		exit 1
		;;
esac

if [ -x /bin/opkg ]; then
	ext="ipk"
else
	ext="apk"
fi

app_version="$(installed_app_version)"
app_base="${app_version%%-*}"
if [ -z "$app_base" ]; then
	echo "luci-app-nikki is not installed"
	exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "find release for luci-app-nikki $app_base"
wget -q -O "$work/releases.json" "https://api.github.com/repos/$REPO/releases?per_page=20"
TAG=
for tag in $(jsonfilter -i "$work/releases.json" -e '@[*].tag_name'); do
	base="${tag#v}"
	base="${base%%-*}"
	if [ "$base" = "$app_base" ]; then
		TAG="$tag"
		break
	fi
done
if [ -z "$TAG" ]; then
	echo "no release matches luci-app-nikki $app_base"
	exit 1
fi

asset="nikki_${CORE}_${arch}-${branch}.tar.gz"
echo "download $asset from $TAG"
if ! wget -q -O "$work/$asset" "https://github.com/$REPO/releases/download/$TAG/$asset"; then
	echo "release $TAG has no $asset"
	exit 1
fi

core_file=
for file in $(tar -t -z -f "$work/$asset" | sed 's|^\./||'); do
	case "$file" in
		${PKG}_*.${ext}|${PKG}-*.${ext})
			core_file="$file"
			break
			;;
	esac
done
if [ -z "$core_file" ]; then
	echo "archive $asset has no $PKG package"
	exit 1
fi

echo "extract $core_file"
tar -x -z -f "$work/$asset" -C "$work" "$core_file" 2>/dev/null || tar -x -z -f "$work/$asset" -C "$work" "./$core_file"
if [ ! -f "$work/$core_file" ]; then
	echo "failed to extract $core_file"
	exit 1
fi
# The archive is no longer needed. Keep only the core package in tmpfs.
rm -f "$work/$asset"

echo "install $PKG"
install_package "$work/$core_file"

if [ ! -x "$BIN" ]; then
	echo "new core binary is missing: $BIN"
	echo "keeping core $PREV"
	exit 1
fi

uci set nikki.config.core="$CORE"
uci commit nikki

for old in mihomo prizrak kroha; do
	[ "$old" = "$CORE" ] && continue
	echo "remove $(core_package "$old")"
	remove_package "$(core_package "$old")"
done

if [ ! -x "$BIN" ]; then
	echo "new core binary disappeared after removing the previous core"
	uci set nikki.config.core="$PREV"
	uci commit nikki
	exit 1
fi

echo "start service"
/etc/init.d/nikki restart

echo "core: $CORE"
