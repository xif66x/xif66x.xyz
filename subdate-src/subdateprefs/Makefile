TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = SubDatePrefs
SubDatePrefs_FILES = SDRootListController.m ../LDFormatter.m
SubDatePrefs_FRAMEWORKS = UIKit Foundation
SubDatePrefs_PRIVATE_FRAMEWORKS = Preferences
SubDatePrefs_INSTALL_PATH = /Library/PreferenceBundles
SubDatePrefs_CFLAGS = -fobjc-arc -I..

include $(THEOS_MAKE_PATH)/bundle.mk
