TARGET := iphone:clang:latest:15.0
ARCHS  := arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME        := DeltaLite
DeltaLite_FILES   := src/main.mm src/ui.m src/draw.m
DeltaLite_CFLAGS  := -fobjc-arc -O2 -fvisibility=hidden -Wno-deprecated-declarations
DeltaLite_FRAMEWORKS := UIKit Foundation QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
