# `make install` sets it up, `make uninstall` removes every trace.
APP := build/WhatsAppTouchBar.app
DEST := $(HOME)/Applications/WhatsApp Touch Bar.app
# Its name before it had spaces.
OLD := $(HOME)/Applications/WhatsAppTouchBar.app
LABEL := dev.local.WhatsAppTouchBar.opener
AGENT := $(HOME)/Library/LaunchAgents/$(LABEL).plist
# A fixed certificate keeps the Accessibility permission across builds.
CERT := ClaudeTouchBar Local Signing
SIGN := $(shell security find-identity -p codesigning | grep -q "$(CERT)" && echo "$(CERT)" || echo -)
.PHONY: all install uninstall icon
all:
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	swiftc -O -o $(APP)/Contents/MacOS/WhatsAppTouchBar Sources/*.swift
	cp Info.plist $(APP)/Contents/
	cp Resources/* $(APP)/Contents/Resources/
	codesign --force --sign "$(SIGN)" $(APP)
# Draws the app icon again, after a change to scripts/icon.swift.
icon:
	swift scripts/icon.swift Resources/AppIcon.icns
install: all
	-launchctl bootout gui/$$(id -u)/$(LABEL) 2>/dev/null
	mkdir -p ~/Applications
	rm -rf "$(DEST)" "$(OLD)"
	cp -R $(APP) "$(DEST)"
	# Or Spotlight lists the app twice.
	rm -rf $(APP)
	# Or the app can go missing from the Apps view.
	touch "$(DEST)"
	sed -e 's|@HOME@/Applications/WhatsAppTouchBar.app|$(DEST)|' -e 's|@HOME@|$(HOME)|g' agent.plist > $(AGENT)
	launchctl bootstrap gui/$$(id -u) $(AGENT)
uninstall:
	-launchctl bootout gui/$$(id -u)/$(LABEL)
	rm -rf $(AGENT) "$(DEST)" "$(OLD)" ~/Library/Application\ Support/WhatsAppTouchBar
	-tccutil reset Accessibility dev.local.WhatsAppTouchBar
