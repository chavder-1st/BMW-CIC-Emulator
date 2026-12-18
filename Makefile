SHELL := /bin/sh
CXX := xcrun clang++
FLAGS := -std=c++17 -mmacosx-version-min=13.0 -O2 -Wall -Wextra -Werror -Isrc/CIC
CLIENT := src/CIC/Client.cpp src/CIC/Json.mm src/CIC/Loopback.cpp
HEADERS := src/CIC/Client.hpp src/CIC/Loopback.hpp src/CIC/Service.hpp
HEADERS += src/CIC/Window.hpp src/CIC/Updates.hpp
LAB_HEADERS := src/CIC/LabFrame.hpp src/CIC/Bench.hpp src/CIC/LabServices.hpp
WINDOW := src/CIC/Window.mm src/CIC/UpdatePrompt.mm src/CIC/Updates.cpp
DESKTOP := src/CIC/Desktop.mm src/CIC/Service.mm $(WINDOW)
LAB := src/CIC/Lab.mm src/CIC/Bench.mm $(WINDOW) src/CIC/LabFrame.cpp
APPKIT := -framework UniformTypeIdentifiers -framework AppKit -framework QuartzCore
LIBS := -lcurl -framework Foundation
APP := dist/Chavder CIC Native.app
.PHONY: app lab test check review run doctor smoke

app: build/CICNative build/CIC.icns tools/bundle-native.sh src/CIC/Info.plist
	sh tools/bundle-native.sh

lab: build/CICLab build/CIC.icns tools/bundle-native.sh tools/cic-lab.py tools/cic_signals.py src/CIC/Info.plist
	sh tools/bundle-native.sh lab

build/CICLab: $(LAB) $(HEADERS) $(LAB_HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) -fobjc-arc $(LAB) -framework IOKit $(LIBS) $(APPKIT) -o $@

build/CICNative: $(DESKTOP) $(CLIENT) $(HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) -fobjc-arc $(DESKTOP) $(CLIENT) $(LIBS) $(APPKIT) -o $@

build/CIC.icns: assets/CIC.png
	mkdir -p build/CIC.iconset
	for point in 16 32 128 256 512; do \
		sips -Z $$point $< --out build/CIC.iconset/icon_$${point}x$${point}.png >/dev/null || exit 1; \
		sips -Z $$((point * 2)) $< --out build/CIC.iconset/icon_$${point}x$${point}@2x.png >/dev/null || exit 1; \
	done
	iconutil -c icns build/CIC.iconset -o $@

build/client-tests: tests/CIC/ClientTests.mm tests/CIC/ClientTests.cpp $(CLIENT) $(HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) -fobjc-arc $< $(CLIENT) $(LIBS) -o $@

build/service-tests: tests/CIC/ServiceTests.mm src/CIC/Service.mm $(CLIENT) $(HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) -fobjc-arc $< src/CIC/Service.mm $(CLIENT) $(LIBS) -o $@

build/cic-smoke: tools/cic-smoke.cpp
	mkdir -p build
	$(CXX) $(FLAGS) $< -o $@

build/lab-frame-tests: tests/CIC/LabFrameTests.cpp src/CIC/LabFrame.cpp src/CIC/LabFrame.hpp $(HEADERS)
	mkdir -p build
	$(CXX) $(FLAGS) $< src/CIC/LabFrame.cpp -o $@

build/lab-services-tests: tests/CIC/LabServicesTests.cpp src/CIC/LabServices.hpp
	mkdir -p build
	$(CXX) $(FLAGS) $< -o $@

build/update-tests: tests/CIC/UpdateTests.cpp src/CIC/Updates.cpp src/CIC/Updates.hpp
	mkdir -p build
	$(CXX) $(FLAGS) $< src/CIC/Updates.cpp -lcurl -o $@

test: build/client-tests build/cic-smoke build/service-tests build/lab-frame-tests build/lab-services-tests build/update-tests
	./build/update-tests
	./build/lab-services-tests
	python3 -B tests/CIC/lab_signals.py
	./build/lab-frame-tests
	python3 -B tests/CIC/lab_runner.py
	python3 -B tests/CIC/fixture.py build/client-tests
	python3 -B tests/CIC/launch.py build/service-tests
	./build/cic-smoke --self-test

smoke: build/cic-smoke
	./build/cic-smoke "$(CIC_QEMU)"

check: test app lab
	plutil -lint src/CIC/Info.plist
	sh -n tools/bundle-native.sh
	codesign --verify --deep "$(APP)"
	@if otool -L build/CICNative build/CICLab | grep -iq libswift; then echo 'Unexpected Swift dependency'; exit 1; fi

run: app
	open "$(APP)"

review: $(DESKTOP) $(CLIENT) $(HEADERS) $(LAB) $(LAB_HEADERS) tests/CIC/Review.inc tests/CIC/LabReview.inc tests/CIC/Capture.inc
	mkdir -p build/cic-review
	$(CXX) $(FLAGS) -fobjc-arc -DCIC_REVIEW $(DESKTOP) $(CLIENT) $(LIBS) $(APPKIT) -o build/cic-review/host
	./build/cic-review/host -AppleLanguages '(de)'
	./build/cic-review/host -AppleLanguages '(en)'
	$(CXX) $(FLAGS) -fobjc-arc -DCIC_REVIEW $(LAB) -framework IOKit $(LIBS) $(APPKIT) -o build/cic-review/lab
	./build/cic-review/lab -AppleLanguages '(de)'
	./build/cic-review/lab -AppleLanguages '(en)'

doctor:
	uname -m
	sw_vers
	$(CXX) --version
	xcrun --show-sdk-version
	python3 --version
