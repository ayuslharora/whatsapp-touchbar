# `make install` sets it up, `make uninstall` removes every trace.
APP := build/WhatsAppTouchBar.app
LABEL := dev.local.WhatsAppTouchBar.opener
AGENT := $(HOME)/Library/LaunchAgents/$(LABEL).plist
# A fixed certificate keeps the Accessibility permission across builds.
CERT := ClaudeTouchBar Local Signing
SIGN := $(shell security find-identity -p codesigning | grep -q "$(CERT)" && echo "$(CERT)" || echo -)
.PHONY: all install uninstall
all:
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	swiftc -O -o $(APP)/Contents/MacOS/WhatsAppTouchBar Sources/*.swift
	cp Info.plist $(APP)/Contents/
	cp Resources/* $(APP)/Contents/Resources/
	codesign --force --sign "$(SIGN)" $(APP)
install: all
	-launchctl bootout gui/$$(id -u)/$(LABEL) 2>/dev/null
	mkdir -p ~/Applications
	rm -rf ~/Applications/WhatsAppTouchBar.app
	cp -R $(APP) ~/Applications/
	sed 's|@HOME@|$(HOME)|g' agent.plist > $(AGENT)
	launchctl bootstrap gui/$$(id -u) $(AGENT)
uninstall:
	-launchctl bootout gui/$$(id -u)/$(LABEL)
	rm -rf $(AGENT) ~/Applications/WhatsAppTouchBar.app ~/Library/Application\ Support/WhatsAppTouchBar
	-tccutil reset Accessibility dev.local.WhatsAppTouchBar
