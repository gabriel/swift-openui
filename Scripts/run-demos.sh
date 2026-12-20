#!/bin/sh
set -eu

# Swift Build can record the deployment target as the linked SDK, which
# makes macOS use legacy window chrome. Pass the active SDK to Clang too.
sdk=$(xcrun --sdk macosx --show-sdk-path)
exec swift run -Xswiftc -Xclang-linker -Xswiftc -isysroot \
    -Xswiftc -Xclang-linker -Xswiftc "$sdk" OpenUIDemos
