SHELL := /bin/sh
FLAGS := -swift-version 5 -target arm64-apple-macosx13.0 -warnings-as-errors
CORE := $(sort $(wildcard src/Applications/*.swift src/Simulation/*.swift src/Session/*.swift))
SRC := $(CORE) $(sort $(wildcard src/Desktop/*.swift src/Interface/*.swift))
TEST := $(sort $(wildcard tests/*.swift))
APP := dist/Chavder CIC.app
EXE := $(APP)/Contents/MacOS/ChavderCIC
.PHONY: app test check review package run doctor
app: build/ChavderCIC build/Chavder.icns
	sh tools/bundle.sh

build/ChavderCIC: $(SRC)
	mkdir -p build
	xcrun swiftc $(FLAGS) -O -whole-module-optimization -module-name ChavderCIC $(SRC) -o $@

build/Chavder.icns: tools/DrawIcon.swift
	mkdir -p build
	xcrun swift $< build/Chavder.iconset
	iconutil -c icns build/Chavder.iconset -o $@

test:
	mkdir -p build
	xcrun swiftc $(FLAGS) $(CORE) $(TEST) -o build/tests
	./build/tests
	xcrun swiftc $(FLAGS) -O $(CORE) $(TEST) -o build/tests-opt
	./build/tests-opt

check: test app
	plutil -lint src/Desktop/Info.plist
	sh -n tools/install.sh
	sh -n tools/package.sh
	sh -n tools/bundle.sh

run: app
	open "$(APP)"

review: app
	"$(EXE)" --review

package: app
	sh tools/package.sh

doctor:
	uname -m
	sw_vers
	xcrun swiftc --version
	xcrun --show-sdk-version
