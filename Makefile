export THEOS_PACKAGE_SCHEME = rootless

ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DCPDiag
DCPDiag_FILES = Tweak.xm
DCPDiag_CFLAGS = -fobjc-arc -Wno-unused-function -Wno-unused-parameter
DCPDiag_FRAMEWORKS = Foundation CoreFoundation
DCPDiag_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk
