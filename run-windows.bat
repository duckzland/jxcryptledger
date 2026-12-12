@echo off
set "RUN_MODE="

if "%~1"=="--profile" (
    set "RUN_MODE=--profile"
)

setx CMAKE_BUILD_PARALLEL_LEVEL "%NUMBER_OF_PROCESSORS%"

echo Launching Flutter App on Windows with Development Configuration...
flutter run -d windows %RUN_MODE% --no-pub --no-enable-impeller --dart-entrypoint-args "--development"
