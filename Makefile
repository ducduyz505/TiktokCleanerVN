TARGET := iphone:clang:14.5:14.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TikTokCleaner

TikTokCleaner_FILES = Tweak.xm
TikTokCleaner_FRAMEWORKS = UIKit Foundation CoreGraphics
TikTokCleaner_CFLAGS = -fobjc-arc -fno-modules
TikTokCleaner_FRAMEWORKS = UIKit Foundation QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
