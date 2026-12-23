app := "build/NoSleep.app"
process := "NoSleep.app/Contents/MacOS/NoSleep$"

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

# Show what NoSleep, the lid and sleep did, such as `just logs 10m`
logs last="1h":
    /usr/bin/log show --last {{ last }} --style compact --predicate '(process == "NoSleep" AND subsystem == "local.nosleep") OR (process == "kernel" AND (eventMessage BEGINSWITH "PMRD: Clamshell" OR eventMessage BEGINSWITH "PMRD: sleep reason"))'

# Quit the running app and wait for it to close
[private]
quit:
    ! pgrep -qf '{{ process }}' || osascript -e 'quit app id "local.nosleep"'
    for _ in $(seq 50); do pgrep -qf '{{ process }}' || exit 0; sleep 0.1; done; echo "NoSleep is still running" >&2; exit 1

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
