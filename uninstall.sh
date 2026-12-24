#!/bin/sh

# nikki (fork) uninstaller
#
#   wget -O - https://github.com/chrysos-blood/OpenWrt-nikki/raw/refs/heads/main/uninstall.sh | ash
#
# Stops the service, removes every core this fork installs, then deletes
# config, cache, downloaded profiles, and leftover archives.

uninstall_main() {

pkg_installed() {
	if [ -x "/bin/opkg" ]; then
		opkg list-installed "$1" 2>/dev/null | grep -q "^$1 "
		return
	fi
	if [ -x "/usr/bin/apk" ]; then
		apk info -e "$1" >/dev/null 2>&1
		return
	fi
	return 1
}

remove_pkg() {
	local name="$1"
	pkg_installed "$name" || return 0
	echo "remove $name"
	if [ -x "/bin/opkg" ]; then
		opkg remove "$name"
	else
		apk del "$name"
	fi
}

# Stop the running core first so its files and memory can be released.
if [ -x "/etc/init.d/nikki" ]; then
	/etc/init.d/nikki stop >/dev/null 2>&1 || true
	/etc/init.d/nikki disable >/dev/null 2>&1 || true
fi
for proc in mihomo prizrak-core prizrak-kroha; do
	if pidof "$proc" >/dev/null 2>&1; then
		kill "$(pidof "$proc")" >/dev/null 2>&1 || true
	fi
done

if [ -x "/bin/opkg" ]; then
	i18n="$(opkg list-installed 'luci-i18n-nikki-*' | cut -d ' ' -f 1)"
elif [ -x "/usr/bin/apk" ]; then
	i18n="$(apk info 2>/dev/null | grep '^luci-i18n-nikki-' || true)"
else
	i18n=""
fi
for name in $i18n; do
	remove_pkg "$name"
done

remove_pkg luci-app-nikki
remove_pkg nikki
remove_pkg prizrak-kroha
remove_pkg prizrak-core
remove_pkg mihomo-meta
remove_pkg mihomo-alpha

# Package removal can leave a binary behind when the package database no
# longer lists it. These paths are the cores this fork installs.
rm -f /usr/bin/mihomo /usr/libexec/prizrak-core /usr/libexec/prizrak-kroha

# config, cache, downloaded subscriptions, UI, and geo files
rm -f /etc/config/nikki
rm -rf /etc/nikki
rm -rf /var/log/nikki /tmp/log/nikki
rm -rf /var/run/nikki

# archives and keys left by the installer or a core switch
rm -rf /tmp/nikki.* /tmp/nikki-* /tmp/nikki_*
rm -f /tmp/nikki.releases /tmp/nikki.pem /tmp/nikki-key-build.pub /tmp/key-build.pub

if command -v nft >/dev/null 2>&1; then
	nft delete table inet nikki >/dev/null 2>&1 || true
fi

# remove leftover feed entry
if [ -x "/bin/opkg" ]; then
	if [ -f /etc/opkg/customfeeds.conf ] && grep -q nikki /etc/opkg/customfeeds.conf; then
		sed -i '/nikki/d' /etc/opkg/customfeeds.conf
	fi
elif [ -x "/usr/bin/apk" ]; then
	if [ -f /etc/apk/repositories.d/customfeeds.list ] && grep -q nikki /etc/apk/repositories.d/customfeeds.list; then
		sed -i '/nikki/d' /etc/apk/repositories.d/customfeeds.list
	fi
	rm -f /etc/apk/keys/nikki.pem
fi

echo "removed"

}

# wget | ash runs the script while it is still downloading. The body stays
# inside uninstall_main, so removal starts only after the download finishes.
uninstall_main "$@"
