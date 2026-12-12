APP = build/WorkCal.app
BIN = $(APP)/Contents/MacOS/WorkCal
ICON = $(APP)/Contents/Resources/WorkCal.icns
ICONSET = build/WorkCal.iconset
WIDGET = $(APP)/Contents/PlugIns/WorkCalWidget.appex
EXT = $(WIDGET)/Contents/MacOS/WorkCalWidget
SWIFTC = swiftc -target $(shell uname -m)-apple-macosx14.0 -O
SIGN_IDENTITY ?= -

.DELETE_ON_ERROR:
$(BIN): $(wildcard *.swift) Info.plist Makefile $(EXT) $(ICON)
	mkdir -p $(APP)/Contents/MacOS
	$(SWIFTC) $(filter %.swift,$^) -o $@
	cp Info.plist $(APP)/Contents/
	codesign --force --sign "$(SIGN_IDENTITY)" $(APP)
	codesign --verify --deep --strict $(APP)

$(ICON): Assets/WorkCal.png Tools/AppIcon.swift Makefile
	mkdir -p $(ICONSET) $(@D)
	swift -swift-version 6 Tools/AppIcon.swift $< $(ICONSET)
	iconutil -c icns $(ICONSET) -o $@

$(EXT): $(wildcard Widget/*.swift) Calendar.swift Holidays.swift Widget/Info.plist Widget/Widget.entitlements Makefile
	mkdir -p $(WIDGET)/Contents/MacOS
	$(SWIFTC) -application-extension -parse-as-library -Xlinker -e -Xlinker _NSExtensionMain $(filter %.swift,$^) -o $@
	cp Widget/Info.plist $(WIDGET)/Contents/
	codesign --force --sign "$(SIGN_IDENTITY)" --entitlements Widget/Widget.entitlements $(WIDGET)

.PHONY: run
run: $(BIN)
	open $(APP)
