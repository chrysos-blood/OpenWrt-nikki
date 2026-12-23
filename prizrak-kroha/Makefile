include $(TOPDIR)/rules.mk

PKG_NAME:=prizrak-kroha
PKG_VERSION:=1.19.35
PKG_RELEASE:=1

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.gz
PKG_SOURCE_SUBDIR:=$(PKG_NAME)-$(PKG_VERSION)
PKG_SOURCE_PROTO:=git
PKG_SOURCE_URL:=https://github.com/legiz-ru/Prizrak-Core.git
PKG_SOURCE_VERSION:=v1.19.35-r1
PKG_MIRROR_HASH:=0339c5e8ca81a2b5eb186f90f9ca315b8d4dce16d5323ca9bcfd575777637615

PKG_LICENSE:=GPL3.0+
PKG_MAINTAINER:=Demiurg

PKG_BUILD_DEPENDS:=golang/host
PKG_BUILD_PARALLEL:=1
PKG_BUILD_FLAGS:=no-mips16

PKG_BUILD_VERSION:=v1.19.35-r1-kroha
PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)-$(PKG_VERSION)
PKG_BUILD_TIME:=$(shell date -u -Iseconds)

GO_PKG:=github.com/metacubex/mihomo
GO_PKG_BUILD_PKG:=github.com/metacubex/mihomo
GO_PKG_LDFLAGS_X:=$(GO_PKG)/constant.Version=$(PKG_BUILD_VERSION) $(GO_PKG)/constant.BuildTime=$(PKG_BUILD_TIME)
# Same tags as Prizrak-Core .github/kroha.sh. gVisor is absent because
# with_gvisor is not set. No UPX.
GO_PKG_TAGS:=with_low_memory,no_tailscale,no_zerotier,no_easytier,no_openvpn,no_masque,no_mieru,no_sudoku,no_trusttunnel,no_shadowquic,no_snell,no_ssr,no_anytls
GO_PKG_INSTALL_BIN_PATH:=/usr/libexec

include $(INCLUDE_DIR)/package.mk
include $(TOPDIR)/feeds/packages/lang/golang/golang-package.mk

define Package/prizrak-kroha
  SECTION:=net
  CATEGORY:=Network
  TITLE:=Prizrak Kroha proxy
  URL:=https://core.prizrak.app
  DEPENDS:=$(GO_ARCH_DEPENDS) +ca-bundle +ip-full +kmod-inet-diag +kmod-tun
  # nikki depends on virtual +mihomo. Providing it lets nikki install when
  # only this core is present. fork-release names mihomo-meta explicitly so
  # the SDK does not substitute this package for mihomo-meta.
  PROVIDES:=mihomo
endef

define Package/prizrak-kroha/description
  Lighter optional build of Prizrak-Core git tag v1.19.35-r1 for routers
  with little flash. Installed as /usr/libexec/prizrak-kroha.
  TUN stacks system and mips stay; gVisor, mixed, and several protocols
  are left out. Does not provide /usr/bin/mihomo and does not replace
  mihomo-meta.
endef

define Package/prizrak-kroha/install
	$(INSTALL_DIR) $(1)/usr/libexec
	$(INSTALL_BIN) $(GO_PKG_BUILD_BIN_DIR)/mihomo $(1)/usr/libexec/prizrak-kroha
endef

define Build/Prepare
	$(Build/Prepare/Default)
	$(RM) -r $(PKG_BUILD_DIR)/rules/logic_test
endef

$(eval $(call GoBinPackage,prizrak-kroha))
$(eval $(call BuildPackage,prizrak-kroha))
