set dotenv-load

ssh := "ssh " + env("DISPLAY_SSH_OPTIONS", "")
host := env("DISPLAY_HOST", "")
products := "build/Build/Products/Release"

generate:
    xcodegen generate --quiet

build scheme: generate
    xcodebuild -project Sidepane.xcodeproj -scheme {{scheme}} -configuration Release -destination 'generic/platform=macOS' -derivedDataPath build -quiet build

# Build the MacBook app and open it
run: (build "Sidepane")
    -osascript -e 'quit app id "io.github.oscnord.sidepane"'
    ditto {{products}}/Sidepane.app /Applications/Sidepane.app
    open /Applications/Sidepane.app

# Build the iMac app, copy it there and open it
deploy: (build "SidepaneDisplay")
    -{{ssh}} {{host}} "pkill -x 'Sidepane Display'"
    rsync -a --delete -e "{{ssh}}" "{{products}}/Sidepane Display.app" "{{host}}:/Applications/"
    {{ssh}} {{host}} "open '/Applications/Sidepane Display.app'"

# Build the camera, which needs an Apple developer account, and open its installer
camera: generate
    xcodebuild -project Sidepane.xcodeproj -scheme SidepaneCamera -configuration Release -destination 'platform=macOS' -derivedDataPath build -allowProvisioningUpdates -allowProvisioningDeviceRegistration -quiet CURRENT_PROJECT_VERSION=$(date +%y%m%d.%H%M) build
    -pkill -x "Sidepane Camera"
    ditto "{{products}}/Sidepane Camera.app" "/Applications/Sidepane Camera.app"
    open "/Applications/Sidepane Camera.app"
