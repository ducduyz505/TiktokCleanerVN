export THEOS_NO_MODULES = 1
TARGET := iphone:clang:latest:14.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TikTokVN
TikTokVN_FILES = Tweak.xm
TikTokVN_FRAMEWORKS = UIKit AVFoundation Foundation
ADDITIONAL_CFLAGS = -fno-modules -Wno-unused-command-line-argument
TikTokVN_CFLAGS = -fno-modules -Wno-unused-command-line-argument

include $(THEOS_MAKE_PATH)/tweak.mk