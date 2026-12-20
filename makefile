# Copyright (C) 2026 Devin Shwagginz

CRYSTAL_FLAGS := -DRANGECHECK -DPRECOMPUTED
EXEC := doo-cr
OUTDIR := ./bin/pkg
SIGN_ID ?= -

RELEASE ?= 0
ifeq ($(RELEASE), 1)
    CRYSTAL_FLAGS += --release
endif

ifeq ($(OS),Windows_NT)
    DETECTED_OS := Windows
		CURRENT_DIR := $(shell cygpath -m "$(CURDIR)")
		CRYSTAL_LIBRARY_PATH = crystal env CRYSTAL_EXEC_PATH
else
    UNAME_S := $(shell uname -s)
		CURRENT_DIR := $(CURDIR)
		CRYSTAL_LIBRARY_PATH = crystal env CRYSTAL_LIBRARY_PATH
    ifeq ($(UNAME_S),Linux)
        DETECTED_OS := Linux
    endif
    ifeq ($(UNAME_S),Darwin)
        DETECTED_OS := macOS
    endif
endif

ifeq ($(DETECTED_OS),Windows)
	LIB_EXT := dll
	RLMAKE := cmake --build . --config Release
	AMMAKE := cmake --build .
	RLOUT := libraylib.dll
	AMOUT := libADLMIDI.dll
	CRYMBLE_LIBS := ./rsrc/crymble/sfml3/lib/win32/sfml-graphics-3.dll \
	./rsrc/crymble/sfml3/lib/win32/sfml-system-3.dll \
	./rsrc/crymble/sfml3/lib/win32/sfml-window-3.dll \
	./rsrc/crymble/csfml3/lib/win32/csfml-graphics-3.dll \
	./rsrc/crymble/csfml3/lib/win32/csfml-system-3.dll \
	./rsrc/crymble/csfml3/lib/win32/csfml-window-3.dll
	CHANGE_LIB_NAMES := 
	CRYSTAL_LIBS := libiconv-2.dll libgc-1.dll libwinpthread-1.dll libpcre2-8-0.dll libstdc++-6.dll libgcc_s_seh-1.dll libcrypto-4-x64.dll libssl-4-x64.dll libz-1.dll 
	PREREQS := pacman -S --noconfirm mingw-w64-ucrt-x86_64-gcc \
            mingw-w64-ucrt-x86_64-crystal \
            mingw-w64-ucrt-x86_64-pkg-config \
            mingw-w64-ucrt-x86_64-pcre2 \
            mingw-w64-ucrt-x86_64-libyaml \
            mingw-w64-ucrt-x86_64-openssl \
            mingw-w64-ucrt-x86_64-cmake \
            mingw-w64-ucrt-x86_64-shards \
						mingw-w64-ucrt-x86_64-rcedit \
            git
	CRYMBLE := -L$(CURRENT_DIR)/rsrc/crymble/sfml3/lib/win32 -L$(CURRENT_DIR)/rsrc/crymble/csfml3/lib/win32
else ifeq ($(DETECTED_OS),Linux)
	LIB_EXT := so
	RLMAKE := make -Bj4 SHARED_RAYLIB=YES PLATFORM=PLATFORM_DESKTOP
	AMMAKE := make
	RLOUT := libraylib.so.6.0.0
	AMOUT := libADLMIDI.so.1.6.3
	CRYMBLE_LIBS := ./rsrc/crymble/sfml3/lib/linux/libsfml-graphics.so.3.0 \
	./rsrc/crymble/sfml3/lib/linux/libsfml-window.so.3.0 \
	./rsrc/crymble/sfml3/lib/linux/libsfml-system.so.3.0 \
	./rsrc/crymble/csfml3/lib/linux/libcsfml-graphics.so.3.0 \
	./rsrc/crymble/csfml3/lib/linux/libcsfml-window.so.3.0 \
	./rsrc/crymble/csfml3/lib/linux/libcsfml-system.so.3.0
	CHANGE_LIB_NAMES := patchelf --replace-needed libADLMIDI.$(LIB_EXT).1 libADLMIDI.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libraylib.$(LIB_EXT).600 libraylib.$(LIB_EXT) $(OUTDIR)/$(EXEC)
	CRYSTAL_LIBS :=
	PREREQS := sudo apt update && \
	sudo apt install -y git libfuse2 wget make curl libx11-dev libxrandr-dev libxinerama-dev libxcursor-dev libxi-dev libgl1-mesa-dev xserver-xorg-dev && \
	curl -fsSL https://crystal-lang.org/install.sh | sudo bash
	CRYMBLE := -L$(CURRENT_DIR)/rsrc/crymble/sfml3/lib/linux -L$(CURRENT_DIR)/rsrc/crymble/csfml3/lib/linux -Wl,-rpath,\$$ORIGIN
else ifeq ($(DETECTED_OS),macOS)
	LIB_EXT := dylib
	RLMAKE := make -Bj4 SHAREDLIBS="-lglfw -framework OpenGL -framework OpenAL -framework Cocoa" SHARED_RAYLIB=YES PLATFORM=PLATFORM_DESKTOP
	AMMAKE := make
	RLOUT := libraylib.6.0.0.dylib
	AMOUT := libADLMIDI.1.6.3.dylib
	CRYMBLE_LIBS := ./rsrc/crymble/sfml3/lib/macos/libsfml-graphics.dylib \
	./rsrc/crymble/sfml3/lib/macos/libsfml-window.dylib \
	./rsrc/crymble/sfml3/lib/macos/libsfml-system.dylib \
	./rsrc/crymble/csfml3/lib/macos/libcsfml-graphics.dylib \
	./rsrc/crymble/csfml3/lib/macos/libcsfml-window.dylib \
	./rsrc/crymble/csfml3/lib/macos/libcsfml-system.dylib
	CHANGE_LIB_NAMES := install_name_tool -change "@rpath/libADLMIDI.1.$(LIB_EXT)" "@rpath/libADLMIDI.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -change "@rpath/libraylib.600.$(LIB_EXT)" "@rpath/libraylib.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -change "@rpath/libsfml-graphics.3.0.$(LIB_EXT)" "@rpath/libsfml-graphics.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -change "@rpath/libsfml-window.3.0.$(LIB_EXT)" "@rpath/libsfml-window.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -change "@rpath/libsfml-system.3.0.$(LIB_EXT)" "@rpath/libsfml-system.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -change "@rpath/libcsfml-graphics.3.0.$(LIB_EXT)" "@rpath/libcsfml-graphics.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -change "@rpath/libcsfml-window.3.0.$(LIB_EXT)" "@rpath/libcsfml-window.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -change "@rpath/libcsfml-system.3.0.$(LIB_EXT)" "@rpath/libcsfml-system.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && \
	install_name_tool -add_rpath "@executable_path/../Frameworks/" $(OUTDIR)/$(EXEC)
	CRYSTAL_LIBS :=
	CRYMBLE := -L$(CURRENT_DIR)/rsrc/crymble/sfml3/lib/macos -L$(CURRENT_DIR)/rsrc/crymble/csfml3/lib/macos
endif

.PHONY: all package clean prereq quick
all: prereq libraylib.$(LIB_EXT) libADLMIDI.$(LIB_EXT) $(addprefix $(OUTDIR)/,$(CRYSTAL_LIBS))
	test -d $(OUTDIR) || mkdir -p $(OUTDIR) && \
	shards update
	crystal build src/doo-cr.cr $(CRYSTAL_FLAGS) -o $(OUTDIR)/$(EXEC) --link-flags="-L$(CURRENT_DIR) -LC:/msys64/clangarm64/lib $(CRYMBLE)"
	cp -f libraylib.$(LIB_EXT) $(OUTDIR)
	cp -f libADLMIDI.$(LIB_EXT) $(OUTDIR)

	$(CHANGE_LIB_NAMES)
	$(MAKE) package

package: 
ifeq ($(DETECTED_OS),macOS)
	cp -Rf ./rsrc/doo-cr.app ./bin/
	cp -f libraylib.dylib ./bin/doo-cr.app/Contents/Frameworks/
	cp -f libADLMIDI.dylib ./bin/doo-cr.app/Contents/Frameworks/
	cp -f $(OUTDIR)/doo-cr ./bin/doo-cr.app/Contents/MacOS/doo-cr_bin
	cp -Lf $(CRYMBLE_LIBS) ./bin/doo-cr.app/Contents/Frameworks/
	chmod +x "./bin/doo-cr.app/Contents/MacOS/doo-cr_bin"
	chmod +x "./bin/doo-cr.app/Contents/MacOS/doo-cr"
	find ./bin/doo-cr.app -name .gitkeep -delete
	xattr -rc ./bin/doo-cr.app
	for f in ./bin/doo-cr.app/Contents/Frameworks/*.dylib; do \
		codesign --force --sign "$(SIGN_ID)" "$$f"; \
	done
	codesign --force --sign "$(SIGN_ID)" ./bin/doo-cr.app/Contents/MacOS/doo-cr_bin
	codesign --force --sign "$(SIGN_ID)" ./bin/doo-cr.app
	codesign --verify --deep --strict --verbose=2 ./bin/doo-cr.app
	rm -rf $(OUTDIR)/doo-cr.app
	mv -f $(OUTDIR)/* $(OUTDIR)/..
	mv -f ./bin/doo-cr.app $(OUTDIR)
else ifeq ($(DETECTED_OS),Linux)
	cp -Lf $(CRYMBLE_LIBS) $(OUTDIR)
	for f in $(OUTDIR)/$(EXEC) $(OUTDIR)/libsfml-*.so.3.0 $(OUTDIR)/libcsfml-*.so.3.0; do \
		patchelf --set-rpath '$$ORIGIN' "$$f"; \
	done
	wget -c "https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage" -O ./linuxdeploy.AppImage
	chmod +x ./linuxdeploy.AppImage
	./linuxdeploy.AppImage --appimage-extract-and-run \
		--appdir ./bin/doo-cr.AppDir \
		--output appimage \
		--executable $(OUTDIR)/$(EXEC) \
		--icon-file ./logo/doo-cr-512x512.png \
		--desktop-file ./rsrc/doo-cr.desktop \
		--library $(OUTDIR)/libADLMIDI.$(LIB_EXT) \
		--library $(OUTDIR)/libraylib.$(LIB_EXT)
	rm ./linuxdeploy.AppImage
	rm -rf ./bin/doo-cr.AppDir
	mv -f $(OUTDIR)/* $(OUTDIR)/..
	mv -f ./doo-cr-*.AppImage $(OUTDIR)/doo-cr.AppImage
	cp -f ./DOOM1.WAD $(OUTDIR)
	
else ifeq ($(DETECTED_OS),Windows)
	cp -f ./DOOM1.WAD $(OUTDIR)
	cp -f $(CRYMBLE_LIBS) $(OUTDIR)
	rcedit $(OUTDIR)/$(EXEC).exe --set-icon ./logo/doo-cr.ico

ifneq ($(and $(PFX_BASE64),$(PFX_PASSWORD)),)
	echo "$$PFX_BASE64" | base64 -d > cert.pfx
	./rsrc/signtool sign //f cert.pfx //p "$$PFX_PASSWORD" //fd SHA256 //tr http://timestamp.digicert.com //td SHA256 $(OUTDIR)/$(EXEC).exe
	rm -f cert.pfx
else
	./rsrc/signtool sign //a //fd SHA256 //tr http://timestamp.digicert.com //td SHA256 $(OUTDIR)/$(EXEC).exe
endif
endif

clean:
	rm -rf raylib
	rm -rf libADLMIDI
	rm -rf $(OUTDIR)
	rm libraylib.$(LIB_EXT)
	rm libADLMIDI.$(LIB_EXT)

prereq:
	$(PREREQS)

quick: $(addprefix $(OUTDIR)/,$(CRYSTAL_LIBS))
	test -d $(OUTDIR) || mkdir -p $(OUTDIR) && \
	crystal build src/doo-cr.cr $(CRYSTAL_FLAGS) -o $(OUTDIR)/$(EXEC) --link-flags="-L$(CURRENT_DIR) -LC:/msys64/clangarm64/lib $(CRYMBLE)"
	cp -f libraylib.$(LIB_EXT) $(OUTDIR)
	cp -f libADLMIDI.$(LIB_EXT) $(OUTDIR)

	$(CHANGE_LIB_NAMES)
	$(MAKE) package

define COPY_LIB
$(OUTDIR)/$(1): $$(shell $(CRYSTAL_LIBRARY_PATH))/$(2)
	test -d $(OUTDIR) || mkdir -p $(OUTDIR)
	-cp -f "$$(shell $(CRYSTAL_LIBRARY_PATH))/$(1)" "$(OUTDIR)/$(1)"
endef

$(foreach lib,$(CRYSTAL_LIBS),$(eval $(call COPY_LIB,$(lib)))) 

libraylib.$(LIB_EXT):
	test -d raylib || git clone --depth 1 --branch 6.0 --recursive https://github.com/raysan5/raylib 
	sed -i.bak 's/^    #define SUPPORT_SCREEN_CAPTURE          1/\/\/    #define SUPPORT_SCREEN_CAPTURE          1/' raylib/src/config.h
	cd raylib && \
	test -d build || mkdir build && \
	cd build && \
	cmake .. -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DCMAKE_POLICY_VERSION_MINIMUM="3.5" && \
	$(RLMAKE) && \
	cp ./raylib/$(RLOUT) ../../libraylib.$(LIB_EXT)

libADLMIDI.$(LIB_EXT):
	test -d libADLMIDI || git clone https://github.com/Wohlstand/libADLMIDI
	cd libADLMIDI && \
	test -d build || mkdir build && \
	cd build && \
	cmake -DCMAKE_BUILD_TYPE=Release -DlibADLMIDI_SHARED=ON .. && \
	$(AMMAKE) && \
	cp ./$(AMOUT) ../../libADLMIDI.$(LIB_EXT)