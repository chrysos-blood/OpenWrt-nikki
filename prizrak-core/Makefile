include $(TOPDIR)/rules.mk

PKG_NAME:=prizrak-core
PKG_VERSION:=1.19.35
PKG_RELEASE:=1

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.gz
PKG_SOURCE_SUBDIR:=$(PKG_NAME)-$(PKG_VERSION)
PKG_SOURCE_PROTO:=git
PKG_SOURCE_URL:=https://github.com/legiz-ru/Prizrak-Core.git
PKG_SOURCE_VERSION:=v1.19.35-r1
PKG_MIRROR_HASH:=0c0be778358cda065ed7dd39db8545006c73d6e26ebae65ad4fcd525f01971aa

PKG_LICENSE:=GPL3.0+
PKG_MAINTAINER:=Demiurg

PKG_BUILD_DEPENDS:=golang/host
PKG_BUILD_PARALLEL:=1
PKG_BUILD_FLAGS:=no-mips16

PKG_BUILD_VERSION:=v1.19.35-r1
PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)-$(PKG_VERSION)
PKG_BUILD_TIME:=$(shell date -u -Iseconds)

GO_PKG:=github.com/metacubex/mihomo
GO_PKG_BUILD_PKG:=github.com/metacubex/mihomo
GO_PKG_LDFLAGS_X:=$(GO_PKG)/constant.Version=$(PKG_BUILD_VERSION) $(GO_PKG)/constant.BuildTime=$(PKG_BUILD_TIME)
GO_PKG_TAGS:=with_gvisor
GO_PKG_INSTALL_BIN_PATH:=/usr/libexec

include $(INCLUDE_DIR)/package.mk
include $(TOPDIR)/feeds/packages/lang/golang/golang-package.mk

define Package/prizrak-core
  SECTION:=net
  CATEGORY:=Network
  TITLE:=Prizrak-Core proxy
  URL:=https://core.prizrak.app
  DEPENDS:=$(GO_ARCH_DEPENDS) +ca-bundle +ip-full +kmod-inet-diag +kmod-tun
  # nikki depends on virtual +mihomo. Providing it lets nikki install when
  # only this core is present. fork-release names mihomo-meta explicitly so
  # the SDK does not substitute this package for mihomo-meta.
  PROVIDES:=mihomo
endef

define Package/prizrak-core/description
  Optional proxy core built from the Prizrak-Core git tag v1.19.35-r1
  (with gVisor). Installed as /usr/libexec/prizrak-core.
  Does not provide /usr/bin/mihomo and does not replace mihomo-meta.
endef

define Package/prizrak-core/install
	$(INSTALL_DIR) $(1)/usr/libexec
	$(INSTALL_BIN) $(GO_PKG_BUILD_BIN_DIR)/mihomo $(1)/usr/libexec/prizrak-core
endef

define Build/Prepare
	$(Build/Prepare/Default)
	$(RM) -r $(PKG_BUILD_DIR)/rules/logic_test
endef

$(eval $(call GoBinPackage,prizrak-core))
$(eval $(call BuildPackage,prizrak-core))
