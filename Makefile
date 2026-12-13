APP = build/WorkCal.app
BIN = $(APP)/Contents/MacOS/WorkCal
RESOURCES = $(APP)/Contents/Resources
CATALOG = build/Assets.xcassets
ACTOOL := $(shell xcrun --find actool 2>/dev/null || echo $(wildcard /Applications/Xcode.app/Contents/Developer/usr/bin/actool))
ICONSET = $(if $(ACTOOL),$(CATALOG)/AppIcon.appiconset,build/WorkCal.iconset)
ICON = $(RESOURCES)/$(if $(ACTOOL),Assets.car,AppIcon.icns)
WIDGET = $(APP)/Contents/PlugIns/WorkCalWidget.appex
EXT = $(WIDGET)/Contents/MacOS/WorkCalWidget
SWIFTC = swiftc -target $(shell uname -m)-apple-macosx14.0 -O
SIGN_IDENTITY ?= -

.DELETE_ON_ERROR:
$(BIN): $(wildcard *.swift) Info.plist Makefile $(EXT) $(ICON)
	mkdir -p $(APP)/Contents/MacOS
	$(SWIFTC) $(filter %.swift,$^) -o $@
	cp Info.plist $(APP)/Contents/
ifneq ($(ACTOOL),)
	plutil -insert CFBundleIconName -string AppIcon $(APP)/Contents/Info.plist
endif
	codesign --force --sign "$(SIGN_IDENTITY)" $(APP)
	codesign --verify --deep --strict $(APP)

$(ICON): Assets/WorkCal.png Tools/AppIcon.swift Makefile
	mkdir -p $(ICONSET) $(@D)
	rm -f $(RESOURCES)/WorkCal.icns
	swift -swift-version 6 Tools/AppIcon.swift $< $(ICONSET)
ifneq ($(ACTOOL),)
	"$(ACTOOL)" --compile $(RESOURCES) --platform macosx --minimum-deployment-target 14.0 \
		--target-device mac --app-icon AppIcon --output-partial-info-plist build/Icon.plist $(CATALOG)
else
	rm -f $(RESOURCES)/Assets.car
	iconutil -c icns $(ICONSET) -o $@
endif

$(EXT): $(wildcard Widget/*.swift) Calendar.swift Holidays.swift Widget/Info.plist Widget/Widget.entitlements Makefile
	mkdir -p $(WIDGET)/Contents/MacOS
	$(SWIFTC) -application-extension -parse-as-library -Xlinker -e -Xlinker _NSExtensionMain $(filter %.swift,$^) -o $@
	cp Widget/Info.plist $(WIDGET)/Contents/
	codesign --force --sign "$(SIGN_IDENTITY)" --entitlements Widget/Widget.entitlements $(WIDGET)

.PHONY: run
run: $(BIN)
	open $(APP)
