TARGET := iphone:clang:latest:14.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TikTokVN
TikTokVN_FILES = Tweak.xm
TikTokVN_FRAMEWORKS = UIKit AVFoundation Foundation
TikTokVN_LDFLAGS += -Wl,-ld_classic

include $(THEOS_MAKE_PATH)/tweak.mk
