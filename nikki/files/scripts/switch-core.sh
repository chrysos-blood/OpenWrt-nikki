#!/bin/sh

# Replace the installed proxy core.
# Remove the previous core first so it does not occupy overlay space, then
# download only the selected core package, install it, and start the service.
# If the download or install fails, restore the previous core package from
# the same release when possible. UCI is changed only when the selected
# binary is present.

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
	# Same listing the status page uses. apk prints either
	# "luci-app-nikki-1.27.8-r1 ..." or "luci-app-nikki 1.27.8-r1".
	apk list -I luci-app-nikki 2>/dev/null | awk '
		$1 == "luci-app-nikki" { print $2; exit }
		$1 ~ /^luci-app-nikki-[0-9]/ { sub(/^luci-app-nikki-/, "", $1); print $1; exit }
	'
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
	# nikki depends on virtual mihomo, so the current core cannot be removed
	# unless the package manager is allowed to break that dependency.
	if [ -x /bin/opkg ]; then
		opkg remove --force-depends "$1"
	else
		apk del --force-depends "$1" || apk del --force-broken-world "$1" || apk del "$1"
	fi
}

install_package() {
	if [ -x /bin/opkg ]; then
		opkg install "$1"
	else
		apk add --allow-untrusted "$1"
	fi
}

fetch_core_package() {
	local core="$1"
	local pkg asset core_file file
	pkg="$(core_package "$core")"
	asset="nikki_${core}_${arch}-${branch}.tar.gz"
	echo "download $asset from $TAG"
	if ! wget -q -O "$work/$asset" "https://github.com/$REPO/releases/download/$TAG/$asset"; then
		echo "release $TAG has no $asset"
		return 1
	fi
	core_file=
	for file in $(tar -t -z -f "$work/$asset" | sed 's|^\./||'); do
		case "$file" in
			${pkg}_*.${ext}|${pkg}-*.${ext})
				core_file="$file"
				break
				;;
		esac
	done
	if [ -z "$core_file" ]; then
		echo "archive $asset has no $pkg package"
		rm -f "$work/$asset"
		return 1
	fi
	echo "extract $core_file"
	tar -x -z -f "$work/$asset" -C "$work" "$core_file" 2>/dev/null || tar -x -z -f "$work/$asset" -C "$work" "./$core_file"
	rm -f "$work/$asset"
	if [ ! -f "$work/$core_file" ]; then
		echo "failed to extract $core_file"
		return 1
	fi
	FETCHED_PACKAGE="$work/$core_file"
}

restore_previous() {
	local prev_bin
	prev_bin="$(core_binary "$PREV")"
	echo "restore previous core $PREV"
	if [ -x "$prev_bin" ]; then
		uci set nikki.config.core="$PREV"
		uci commit nikki
		/etc/init.d/nikki restart
		return 0
	fi
	if ! fetch_core_package "$PREV"; then
		echo "could not download the previous core package"
		return 1
	fi
	if ! install_package "$FETCHED_PACKAGE"; then
		echo "could not reinstall the previous core package"
		return 1
	fi
	if [ ! -x "$prev_bin" ]; then
		echo "previous core binary is still missing: $prev_bin"
		return 1
	fi
	uci set nikki.config.core="$PREV"
	uci commit nikki
	/etc/init.d/nikki restart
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

# Resolve the release before removing anything. The lookup is a small JSON
# file and does not place a second core on overlay.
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

echo "stop service"
/etc/init.d/nikki stop

# Free overlay before the new core is downloaded or installed.
for old in mihomo prizrak kroha; do
	[ "$old" = "$CORE" ] && continue
	echo "remove $(core_package "$old")"
	remove_package "$(core_package "$old")"
done

if ! fetch_core_package "$CORE"; then
	echo "download failed"
	restore_previous || true
	exit 1
fi

echo "install $PKG"
if ! install_package "$FETCHED_PACKAGE"; then
	echo "install failed"
	restore_previous || true
	exit 1
fi

if [ ! -x "$BIN" ]; then
	echo "new core binary is missing: $BIN"
	restore_previous || true
	exit 1
fi

uci set nikki.config.core="$CORE"
uci commit nikki

echo "start service"
/etc/init.d/nikki restart

echo "core: $CORE"
