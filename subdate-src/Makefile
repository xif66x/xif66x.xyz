TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SubDate
SubDate_FILES = Tweak.x LDFormatter.m
SubDate_CFLAGS = -fobjc-arc
SubDate_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += subdateprefs
include $(THEOS_MAKE_PATH)/aggregate.mk
