TARGET := iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = Aweme

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TikTokCleaner

TikTokCleaner_FILES = Tweak.xm
TikTokCleaner_CFLAGS = -fobjc-arc
TikTokCleaner_FRAMEWORKS = UIKit Foundation CoreGraphics

include $(THEOS)/makefiles/tweak.mk