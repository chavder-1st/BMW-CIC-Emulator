SHELL := /bin/sh
CXX := xcrun clang++
FLAGS := -std=c++17 -mmacosx-version-min=13.0 -O2 -Wall -Wextra -Werror -Isrc/CIC
CLIENT := src/CIC/Client.cpp src/CIC/Json.mm src/CIC/Loopback.cpp
HEADERS := src/CIC/Client.hpp src/CIC/Loopback.hpp src/CIC/Service.hpp
DESKTOP := src/CIC/Desktop.mm src/CIC/Service.mm
LIBS := -lcurl -framework Foundation
APP := dist/Chavder CIC Native.app
.PHONY: app test check review run doctor smoke

app: build/CICNative build/CIC.icns tools/bundle-native.sh src/CIC/Info.plist
	sh tools/bundle-native.sh

build/CICNative: $(DESKTOP) $(CLIENT) $(HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) -fobjc-arc $(DESKTOP) $(CLIENT) $(LIBS) -framework AppKit -framework QuartzCore -o $@

build/CIC.icns: assets/CIC.png
	mkdir -p build/CIC.iconset
	for point in 16 32 128 256 512; do \
		sips -Z $$point $< --out build/CIC.iconset/icon_$${point}x$${point}.png >/dev/null || exit 1; \
		sips -Z $$((point * 2)) $< --out build/CIC.iconset/icon_$${point}x$${point}@2x.png >/dev/null || exit 1; \
	done
	iconutil -c icns build/CIC.iconset -o $@

build/client-tests: tests/CIC/ClientTests.mm $(CLIENT) $(HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) -fobjc-arc $< $(CLIENT) $(LIBS) -o $@

build/service-tests: tests/CIC/ServiceTests.mm src/CIC/Service.mm $(CLIENT) $(HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) -fobjc-arc $< src/CIC/Service.mm $(CLIENT) $(LIBS) -o $@

build/cic-smoke: tools/cic-smoke.cpp
	mkdir -p build
	$(CXX) $(FLAGS) $< -o $@

test: build/client-tests build/cic-smoke build/service-tests
	python3 -B tests/CIC/fixture.py build/client-tests
	python3 -B tests/CIC/launch.py build/service-tests
	./build/cic-smoke --self-test

smoke: build/cic-smoke
	./build/cic-smoke "$(CIC_QEMU)"

check: test app
	plutil -lint src/CIC/Info.plist
	sh -n tools/bundle-native.sh
	codesign --verify --deep "$(APP)"
	@if otool -L build/CICNative | grep -iq libswift; then echo 'Unexpected Swift dependency'; exit 1; fi

run: app
	open "$(APP)"

review: $(DESKTOP) $(CLIENT) $(HEADERS) tests/CIC/Review.inc
	mkdir -p build/cic-review
	$(CXX) $(FLAGS) -fobjc-arc -DCIC_REVIEW $(DESKTOP) $(CLIENT) $(LIBS) -framework AppKit -framework QuartzCore -o build/cic-review/host
	./build/cic-review/host -AppleLanguages '(de)'
	./build/cic-review/host -AppleLanguages '(en)'

doctor:
	uname -m
	sw_vers
	$(CXX) --version
	xcrun --show-sdk-version
	python3 --version
