.PHONY: package install upgrade uninstall enable disable

SCRIPT_NAME = restorewindowsonwake
PACKAGE_FILE = $(SCRIPT_NAME).kwinscript

# Detect Plasma version
KPACKAGETOOL := $(shell which kpackagetool6 2>/dev/null || which kpackagetool5 2>/dev/null)
KWRITECONFIG := $(shell which kwriteconfig6 2>/dev/null || which kwriteconfig5 2>/dev/null)

package:
	@echo "Packaging $(PACKAGE_FILE)..."
	@rm -f $(PACKAGE_FILE)
	@zip -r $(PACKAGE_FILE) metadata.json contents/
	@echo "Created $(PACKAGE_FILE)"

install: package
	$(KPACKAGETOOL) --type KWin/Script --install $(PACKAGE_FILE)
	@echo "Installed. Enable it with: make enable"

upgrade: package
	$(KPACKAGETOOL) --type KWin/Script --upgrade $(PACKAGE_FILE)
	@echo "Upgraded. Reload KWin with: qdbus org.kde.KWin /KWin reconfigure"

uninstall:
	$(KPACKAGETOOL) --type KWin/Script --remove $(SCRIPT_NAME)
	@echo "Uninstalled."

enable:
	$(KWRITECONFIG) --file kwinrc --group Plugins --key $(SCRIPT_NAME)Enabled true
	qdbus org.kde.KWin /KWin reconfigure 2>/dev/null || true
	@echo "Enabled and KWin reloaded."

disable:
	$(KWRITECONFIG) --file kwinrc --group Plugins --key $(SCRIPT_NAME)Enabled false
	qdbus org.kde.KWin /KWin reconfigure 2>/dev/null || true
	@echo "Disabled and KWin reloaded."
