# Copyright (C) 2026 Devin Shwagginz

CRYSTAL_FLAGS := -DRANGECHECK -DPRECOMPUTED
EXEC := doo-cr
OUTDIR := ./bin



ifeq ($(OS),Windows_NT)
    # Windows-specific settings
    DETECTED_OS := Windows
		CURRENT_DIR := $(shell cygpath -m "$(CURDIR)")
		CRYSTAL_LIBRARY_PATH := $(shell crystal env CRYSTAL_EXEC_PATH)
else
    # Call uname on Unix-like environments
    UNAME_S := $(shell uname -s)
		CURRENT_DIR := $(CURDIR)
		CRYSTAL_LIBRARY_PATH := $(shell crystal env CRYSTAL_LIBRARY_PATH)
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
	CRYMBLE_LIBS := ./rsrc/crymble/sfml3/lib/win32/sfml-graphics.lib \
	./rsrc/crymble/sfml3/lib/win32/sfml-system.lib \
	./rsrc/crymble/sfml3/lib/win32/sfml-window.lib \
	./rsrc/crymble/csfml3/lib/win32/csfml-graphics.lib \
	./rsrc/crymble/csfml3/lib/win32/csfml-system.lib \
	./rsrc/crymble/csfml3/lib/win32/csfml-window.lib \
	CHANGE_LIB_NAMES := 
	CRYSTAL_LIBS := libiconv-2.dll libgc-1.dll libwinpthread-1.dll libpcre2-8-0.dll libpcre-2-8-0.dll
	PREREQS := pacman -S --noconfirm mingw-w64-ucrt-x86_64-gcc \
            mingw-w64-ucrt-x86_64-crystal \
            mingw-w64-ucrt-x86_64-pkg-config \
            mingw-w64-ucrt-x86_64-pcre2 \
            mingw-w64-ucrt-x86_64-libyaml \
            mingw-w64-ucrt-x86_64-openssl \
            mingw-w64-ucrt-x86_64-cmake \
            mingw-w64-ucrt-x86_64-shards \
            git
	CRYMBLE := -L$(CURRENT_DIR)/rsrc/crymble/sfml3/lib/win32 -L$(CURRENT_DIR)/rsrc/crymble/csfml3/lib/win32
else ifeq ($(DETECTED_OS),Linux)
	LIB_EXT := so
	RLMAKE := make -Bj4 SHARED_RAYLIB=YES PLATFORM=PLATFORM_DESKTOP
	AMMAKE := make
	RLOUT := libraylib.so.6.0.0
	AMOUT := libADLMIDI.so.1.6.3
	CRYMBLE_LIBS := ./rsrc/crymble/sfml3/lib/linux/libsfml-graphics.so \
	./rsrc/crymble/sfml3/lib/linux/libsfml-window.so \
	./rsrc/crymble/sfml3/lib/linux/libsfml-system.so \
	./rsrc/crymble/csfml3/lib/linux/libcsfml-graphics.so \
	./rsrc/crymble/csfml3/lib/linux/libcsfml-window.so \
	./rsrc/crymble/csfml3/lib/linux/libcsfml-system.so
	CHANGE_LIB_NAMES := patchelf --replace-needed libADLMIDI.$(LIB_EXT).1 ./libADLMIDI.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libraylib.$(LIB_EXT).600 ./libraylib.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libsfml-graphics.$(LIB_EXT).3.0.0 ./libsfml-graphics.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libsfml-window.$(LIB_EXT).3.0.0 ./libsfml-window.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libsfml-system.$(LIB_EXT).3.0.0 ./libsfml-system.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libcsfml-graphics.$(LIB_EXT).3.0.0 ./libcsfml-graphics.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libcsfml-window.$(LIB_EXT).3.0.0 ./libcsfml-window.$(LIB_EXT) $(OUTDIR)/$(EXEC) && \
	patchelf --replace-needed libcsfml-system.$(LIB_EXT).3.0.0 ./libcsfml-system.$(LIB_EXT) $(OUTDIR)/$(EXEC)
	CRYSTAL_LIBS :=
	PREREQS := sudo apt update && \
	sudo apt install git make curl libx11-dev libxrandr-dev libxinerama-dev libxcursor-dev libxi-dev libgl1-mesa-dev xserver-xorg-dev && \
	curl -fsSL https://crystal-lang.org/install.sh | sudo bash
	CRYMBLE := -L$(CURRENT_DIR)/rsrc/crymble/sfml3/lib/linux -L$(CURRENT_DIR)/rsrc/crymble/csfml3/lib/linux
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
	test -d $(OUTDIR) || mkdir $(OUTDIR) && \
	shards install
	shards update
	crystal build src/doo-cr.cr $(CRYSTAL_FLAGS) -o $(OUTDIR)/$(EXEC) --link-flags="-L$(CURRENT_DIR) -LC:/msys64/clangarm64/lib $(CRYMBLE)"
	cp -f libraylib.$(LIB_EXT) $(OUTDIR)
	cp -f libADLMIDI.$(LIB_EXT) $(OUTDIR)

	$(CHANGE_LIB_NAMES)
	$(MAKE) package

package: 
# Package Doo-cr
ifeq ($(DETECTED_OS),macOS)
	cp -Rf ./rsrc/doo-cr.app ./bin/
	cp -f libraylib.dylib ./bin/doo-cr.app/Contents/Frameworks/
	cp -f libADLMIDI.dylib ./bin/doo-cr.app/Contents/Frameworks/
	cp -f ./bin/doo-cr ./bin/doo-cr.app/Contents/MacOS/doo-cr_bin
	cp -Lf $(CRYMBLE_LIBS) ./bin/doo-cr.app/Contents/Frameworks/
	chmod +x "./bin/doo-cr.app/Contents/MacOS/doo-cr_bin"
	chmod +x "./bin/doo-cr.app/Contents/MacOS/doo-cr"
	codesign --force --deep --sign - ./bin/doo-cr.app/Contents/MacOS/doo-cr_bin
	codesign --force --deep --sign - ./bin/doo-cr.app/Contents/MacOS/doo-cr
else ifeq ($(DETECTED_OS),Linux)
	cp -Lf $(CRYMBLE_LIBS) ./bin/
else ifeq ($(DETECTED_OS),Windows)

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
	test -d $(OUTDIR) || mkdir $(OUTDIR) && \
	shards install
	shards update
	crystal build src/doo-cr.cr $(CRYSTAL_FLAGS) -o $(OUTDIR)/$(EXEC) --link-flags="-L$(CURRENT_DIR) -LC:/msys64/clangarm64/lib $(CRYMBLE)"
	cp -f libraylib.$(LIB_EXT) $(OUTDIR)
	cp -f libADLMIDI.$(LIB_EXT) $(OUTDIR)

	$(CHANGE_LIB_NAMES)
	$(MAKE) package

define COPY_LIB
$(OUTDIR)/$(1): $(CRYSTAL_LIBRARY_PATH)/$(2)
	test -d $(OUTDIR) || mkdir $(OUTDIR)
	-cp -f "$(CRYSTAL_LIBRARY_PATH)/$(1)" "$(OUTDIR)/$(1)"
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


