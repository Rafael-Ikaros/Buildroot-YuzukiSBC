################################################################################
#
# epass_drm_app
#
################################################################################

EPASS_DRM_APP_VERSION = 64d3bf9ff750a62ce48c5fdcbe5f4bf2ce51b807
EPASS_DRM_APP_SITE = $(call github,rhodesepass,drm_app_neo,$(EPASS_DRM_APP_VERSION))
EPASS_DRM_APP_LICENSE = GPL-3.0
EPASS_DRM_APP_LICENSE_FILES = COPYING
EPASS_DRM_APP_DEPENDENCIES = host-pkgconf epass-fonts freetype libdrm libevdev libpng lvgl
EPASS_DRM_APP_CONF_OPTS = \
	-DBUILD_SHARED_LIBS=OFF \
	-DFETCHCONTENT_FULLY_DISCONNECTED=ON \
	-DTARGET_PC=OFF

define EPASS_DRM_APP_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(EPASS_DRM_APP_BUILDDIR)/app_360 $(TARGET_DIR)/root/app_360
	$(INSTALL) -D -m 0755 $(EPASS_DRM_APP_BUILDDIR)/app_720 $(TARGET_DIR)/root/app_720
	cp -a $(EPASS_DRM_APP_BUILDDIR)/res $(TARGET_DIR)/root/
endef

$(eval $(cmake-package))
