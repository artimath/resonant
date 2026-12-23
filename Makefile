SHELL := /bin/bash
.DELETE_ON_ERROR:
BLOOD = blood --db .build/db
APP = .build/Resonant.app
BIN = $(APP)/Contents/MacOS/Resonant
RES = $(APP)/Contents/Resources

.PHONY: app test run demo zip web smoke
app: $(BIN)

.build/libresonant.a: package.blood package.lock $(wildcard src/*.blood)
	mkdir -p .build
	blood --frozen pkg fetch
	$(BLOOD) build resonant --emit staticlib --emit-header .build/resonant.h -o $@

$(BIN): .build/libresonant.a $(wildcard Mac/*.swift) Mac/Info.plist LICENSE BLOOD-LICENSE
	mkdir -p $(APP)/Contents/MacOS $(RES) .build/Resonant.iconset
	swiftc -O -target arm64-apple-macos15 -import-objc-header .build/resonant.h Mac/*.swift $< -o $@
	cp Mac/Info.plist $(APP)/Contents/
	cp LICENSE BLOOD-LICENSE $(RES)/
	$@ --icon .build/Resonant.iconset/icon_512x512@2x.png
	for n in 16 32 128 256 512; do for factor in 1 2; do \
	    size=$$((n*factor)); suffix=""; if [[ $$factor == 2 ]]; then suffix="@2x"; fi; \
	    if [[ $$size -lt 1024 ]]; then sips -z $$size $$size .build/Resonant.iconset/icon_512x512@2x.png --out .build/Resonant.iconset/icon_$${n}x$${n}$$suffix.png >/dev/null || exit 1; fi; \
	done; done
	iconutil -c icns .build/Resonant.iconset -o $(RES)/Resonant.icns
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)

test: app
	$(BLOOD) check
	$(BLOOD) test
	$(BIN) --render .build/audio

run: app
	open $(APP)

smoke: app
	$(BIN) --smoke

demo: app
	mkdir -p demo
	$(BIN) --poster demo/Resonant.png
	bash Mac/film.sh $(BIN)

zip: test
	ditto -c -k --keepParent --norsrc $(APP) .build/Resonant-arm64.zip

web:
	mkdir -p .build/site
	blood --frozen pkg fetch
	bash Web/build.sh
	cp Web/index.html Web/style.css Web/*.mjs .build/site/
