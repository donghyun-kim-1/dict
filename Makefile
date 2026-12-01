APP := build/NaverDict.app

.PHONY: build test app run dist icon clean

build:
	swift build

test:
	swift test

# Builds a release binary and assembles $(APP). See Tools/assemble-app.sh for options.
app:
	Tools/assemble-app.sh

run: app
	open $(APP)

# Builds for Apple silicon and packs build/NaverDict-<version>.dmg for installing.
dist:
	Tools/make-dmg.sh

# Redraws Bundle/AppIcon.icns from Tools/draw-icon.swift.
icon:
	swift Tools/draw-icon.swift Bundle/AppIcon.icns

clean:
	rm -rf .build build
