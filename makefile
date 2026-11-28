# Copyright (C) 2026 Devin Shwagginz

CRYSTAL_FLAGS := -DRANGECHECK -DPRECOMPUTED --release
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
else ifeq ($(DETECTED_OS),Linux)
	LIB_EXT := so
	RLMAKE := make -Bj4 SHARED_RAYLIB=YES PLATFORM=PLATFORM_DESKTOP
	AMMAKE := make
	RLOUT := libraylib.so.6.0.0
	AMOUT := libADLMIDI.so.1.6.3
	CHANGE_LIB_NAMES := patchelf --replace-needed libADLMIDI.$(LIB_EXT).1 ./libADLMIDI.$(LIB_EXT) $(OUTDIR)/$(EXEC) && patchelf --replace-needed libraylib.$(LIB_EXT).600 ./libraylib.$(LIB_EXT) $(OUTDIR)/$(EXEC) 
	CRYSTAL_LIBS :=
	PREREQS := sudo apt update && \
	sudo apt install git make curl libx11-dev libxrandr-dev libxinerama-dev libxcursor-dev libxi-dev libgl1-mesa-dev xserver-xorg-dev && \
	curl -fsSL https://crystal-lang.org/install.sh | sudo bash
else ifeq ($(DETECTED_OS),macOS)
	LIB_EXT := dylib
	RLMAKE := make -Bj4 SHAREDLIBS="-lglfw -framework OpenGL -framework OpenAL -framework Cocoa" SHARED_RAYLIB=YES PLATFORM=PLATFORM_DESKTOP
	AMMAKE := make
	RLOUT := libraylib.6.0.0.dylib
	AMOUT := libADLMIDI.1.6.3.dylib
	CHANGE_LIB_NAMES := install_name_tool -change "@rpath/libADLMIDI.1.$(LIB_EXT)" "@rpath/libADLMIDI.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && install_name_tool -change "@rpath/libraylib.600.$(LIB_EXT)" "@rpath/libraylib.$(LIB_EXT)" $(OUTDIR)/$(EXEC) && install_name_tool -add_rpath "@executable_path/../Frameworks/" $(OUTDIR)/$(EXEC)
	CRYSTAL_LIBS :=
endif

.PHONY: all clean prereq quick
all: prereq libraylib.$(LIB_EXT) libADLMIDI.$(LIB_EXT) $(addprefix $(OUTDIR)/,$(CRYSTAL_LIBS))
	test -d $(OUTDIR) || mkdir $(OUTDIR) && \
	shards install
	shards update
	crystal build src/doo-cr.cr $(CRYSTAL_FLAGS) -o $(OUTDIR)/$(EXEC) --link-flags="-L$(CURRENT_DIR) -LC:/msys64/clangarm64/lib"
	cp -f libraylib.$(LIB_EXT) $(OUTDIR)
	cp -f libADLMIDI.$(LIB_EXT) $(OUTDIR)

	$(CHANGE_LIB_NAMES)

# Package Doo-cr
ifeq ($(DETECTED_OS),macOS)
	cp -Rf ./rsrc/doo-cr.app ./bin/
	cp -f libraylib.dylib ./bin/doo-cr.app/Contents/Frameworks/
	cp -f libADLMIDI.dylib ./bin/doo-cr.app/Contents/Frameworks/
	cp -f ./bin/doo-cr ./bin/doo-cr.app/Contents/MacOS/doo-cr_bin
	chmod +x "./bin/doo-cr.app/Contents/MacOS/doo-cr_bin"
	chmod +x "./bin/doo-cr.app/Contents/MacOS/doo-cr"
	codesign --force --deep --sign - ./bin/doo-cr.app/Contents/MacOS/doo-cr_bin
	codesign --force --deep --sign - ./bin/doo-cr.app/Contents/MacOS/doo-cr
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
	crystal build src/doo-cr.cr $(CRYSTAL_FLAGS) -o $(OUTDIR)/$(EXEC) --link-flags="-L$(CURRENT_DIR) -LC:/msys64/clangarm64/lib"
	cp -f libraylib.$(LIB_EXT) $(OUTDIR)
	cp -f libADLMIDI.$(LIB_EXT) $(OUTDIR)

	$(CHANGE_LIB_NAMES)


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


