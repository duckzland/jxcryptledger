#!/bin/bash

echo -e "\033[36mLaunching Flutter App on Linux with Development Configuration...\033[0m"

export CMAKE_BUILD_PARALLEL_LEVEL=$(nproc)

# Execute flutter run and safely pass the argument down to the native binary
flutter run -d linux --no-pub --no-enable-impeller --dart-entrypoint-args "--development"
