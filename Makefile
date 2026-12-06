.PHONY: build app run install test snapshot icon zip clean

build:
	swift build

app:
	scripts/bundle.sh

run: app
	-pkill -x AgentBar
	open build/AgentBar.app

install: app
	-pkill -x AgentBar
	rm -rf /Applications/AgentBar.app
	cp -R build/AgentBar.app /Applications/
	open /Applications/AgentBar.app

test:
	scripts/test.sh

snapshot: build
	.build/debug/AgentBar --snapshot docs/hero-dark.png
	.build/debug/AgentBar --snapshot docs/hero-light.png --light
	sips -Z 1600 docs/hero-*.png >/dev/null

icon:
	swift scripts/make-icon.swift Resources/AppIcon.icns

zip:
	UNIVERSAL=1 scripts/bundle.sh
	cd build && ditto -c -k --keepParent AgentBar.app AgentBar.zip

clean:
	rm -rf .build build
