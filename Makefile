TARGET := iphone:clang:latest:12.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TikTokVN
TikTokVN_FILES = Tweak.xm
TikTokVN_FRAMEWORKS = UIKit Foundation
TikTokVN_CFLAGS = -fno-modules -D_LIBCPP_USING_IF_EXISTS=
TikTokVN_OBJCFLAGS = -fno-modules -D_LIBCPP_USING_IF_EXISTS=

include $(THEOS_MAKE_PATH)/tweak.mk