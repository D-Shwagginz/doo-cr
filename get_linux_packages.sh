#!/bin/bash
is_linux=`uname -s`

if [[ "$is_linux" != *"Linux"* ]]; then
    echo "OS is not Linux, exiting"
    exit 1
fi

if command -v apt >/dev/null 2>&1; then
    echo "Detected apt"
    sudo apt update && \
	sudo apt install -y git libfuse2 wget make cmake curl libx11-dev libxrandr-dev libxinerama-dev libxcursor-dev libxi-dev libgl1-mesa-dev xserver-xorg-dev && \
	curl -fsSL https://crystal-lang.org/install.sh | sudo bash
elif command -v pacman >/dev/null 2>&1; then
    echo "Detected pacman"
    sudo pacman -Sy && sudo pacman -S git fuse2 wget make cmake curl libx11 libxrandr libxinerama libxcursor libxi mesa-utils xorg-server crystal shards patchelf
    elif command -v rpm >/dev/null 2>&1; then
    echo "Detected rpm: RPM Not Implemented"
else
    echo "No known linux package manager installed"
fi
