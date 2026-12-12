APP = build/WorkCal.app
BIN = $(APP)/Contents/MacOS/WorkCal
WIDGET = $(APP)/Contents/PlugIns/WorkCalWidget.appex
EXT = $(WIDGET)/Contents/MacOS/WorkCalWidget
SWIFTC = swiftc -target $(shell uname -m)-apple-macosx14.0 -O
SIGN_IDENTITY ?= -

.DELETE_ON_ERROR:
$(BIN): $(wildcard *.swift) Info.plist Makefile $(EXT)
	mkdir -p $(APP)/Contents/MacOS
	$(SWIFTC) $(filter %.swift,$^) -o $@
	cp Info.plist $(APP)/Contents/
	codesign --force --sign "$(SIGN_IDENTITY)" $(APP)
	codesign --verify --deep --strict $(APP)

$(EXT): $(wildcard Widget/*.swift) Calendar.swift Holidays.swift Widget/Info.plist Widget/Widget.entitlements Makefile
	mkdir -p $(WIDGET)/Contents/MacOS
	$(SWIFTC) -application-extension -parse-as-library -Xlinker -e -Xlinker _NSExtensionMain $(filter %.swift,$^) -o $@
	cp Widget/Info.plist $(WIDGET)/Contents/
	codesign --force --sign "$(SIGN_IDENTITY)" --entitlements Widget/Widget.entitlements $(WIDGET)

.PHONY: run
run: $(BIN)
	open $(APP)
