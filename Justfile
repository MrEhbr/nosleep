app := "build/NoSleep.app"

# Show available targets
help:
    @just --list

# Build the app bundle
build:
    swift build -c release
    rm -rf {{ app }}
    ditto .build/release/NoSleep {{ app }}/Contents/MacOS/NoSleep
    ditto Support/Info.plist {{ app }}/Contents/Info.plist
    ditto Support/AppIcon.icns {{ app }}/Contents/Resources/AppIcon.icns
    codesign --force --sign - {{ app }}

# Build and open the app
run: build quit
    open {{ app }}

# Install the app into ~/Applications and open it
install: build quit
    rm -rf ~/Applications/NoSleep.app
    ditto {{ app }} ~/Applications/NoSleep.app
    open ~/Applications/NoSleep.app

# Quit the running app and wait for it to close
[private]
quit:
    ! pgrep -xq NoSleep || osascript -e 'quit app id "local.nosleep"'
    for _ in $(seq 50); do pgrep -xq NoSleep || exit 0; sleep 0.1; done; echo "NoSleep is still running" >&2; exit 1

# Run lint and tests
check: lint test

# Run tests
test:
    swift test

# Check formatting
lint:
    swift format lint --strict --recursive --configuration .swift-format Package.swift Sources Tests

# Format sources
fmt:
    swift format --in-place --recursive --configuration .swift-format Package.swift Sources Tests
