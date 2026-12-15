.PHONY: build app run install test snapshot artwork icon dmg zip release clean

build:
	swift build

app:
	scripts/bundle.sh

run: app
	-pkill -x AgentBar
	open build/NekoBar.app

install: app
	-pkill -x AgentBar
	rm -rf /Applications/NekoBar.app
	cp -R build/NekoBar.app /Applications/
	open /Applications/NekoBar.app

test:
	scripts/test.sh

artwork: build
	.build/debug/AgentBar --artwork docs/art

snapshot: artwork
	.build/debug/AgentBar --snapshot docs/mochi.gif
	.build/debug/AgentBar --snapshot docs/hero-dark.png
	.build/debug/AgentBar --snapshot docs/hero-light.png --light
	cp docs/hero-light.png docs/og.png
	.build/debug/AgentBar --snapshot docs/art/panel.png --panel --light
	.build/debug/AgentBar --snapshot docs/art/panel-dark.png --panel

icon: artwork
	swift scripts/make-icon.swift Resources/AppIcon.icns

dmg:
	UNIVERSAL=1 scripts/bundle.sh
	scripts/dmg.sh

zip:
	UNIVERSAL=1 scripts/bundle.sh
	cd build && ditto -c -k --keepParent NekoBar.app NekoBar.zip

release:
	scripts/release.sh

clean:
	rm -rf .build build
