@echo off
set "RUN_MODE="

if "%~1"=="--profile" (
    set "RUN_MODE=--profile"
)

[Environment]::SetEnvironmentVariable("CMAKE_BUILD_PARALLEL_LEVEL", "$env:NUMBER_OF_PROCESSORS", "User")

echo Launching Flutter App on Windows with Development Configuration...
flutter run -d windows %RUN_MODE% --no-pub --no-enable-impeller --dart-entrypoint-args "--development"
