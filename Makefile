TARGET := iphone:clang:14.5:14.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
FINALPACKAGE = 1
ADDITIONAL_OBJCFLAGS = -fno-modules

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TikTokCleaner

TikTokCleaner_FILES = Tweak.xm
TikTokCleaner_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk