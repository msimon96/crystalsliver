SHELL := /bin/bash

REPO_ROOT := $(abspath ..)
LOADER_DIR := $(REPO_ROOT)/loader
POSTEX_DIR := $(REPO_ROOT)/postex-loader
BUILD_DIR := build

.PHONY: all objects clean help

help:
	@echo "Targets:"
	@echo "  objects   Build all .o/.bin objects under loader/ and postex-loader/"
	@echo "  clean     Remove build artefacts"
	@echo ""
	@echo "Scripts:"
	@echo "  ./generate.sh <input.dll> [--gmh 0xhex] [--gpa 0xhex] [output.bin]"
	@echo "  ./generate-implant.sh --dll <beacon.dll> [output.bin]"
	@echo ""
	@echo "Aggressor Script (primary CS workflow):"
	@echo "  Load cobalt-glue/crystalkit.cna in CS Script Manager."
	@echo "  BEACON_RDLL_GENERATE and POSTEX_RDLL_GENERATE fire automatically."
	@echo ""
	@echo "Required env: CRYSTAL_PALACE_HOME (dir with crystalpalace.jar)"

objects:
	$(MAKE) -C $(LOADER_DIR) all
	$(MAKE) -C $(POSTEX_DIR) all

clean:
	$(MAKE) -C $(LOADER_DIR) clean
	$(MAKE) -C $(POSTEX_DIR) clean
	rm -rf $(BUILD_DIR)
