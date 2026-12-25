set dotenv-load

ssh := "ssh " + env("DISPLAY_SSH_OPTIONS", "")
host := env("DISPLAY_HOST", "")
products := "build/Build/Products/Release"
driver := "/Library/Audio/Plug-Ins/HAL/Sidepane Microphone.driver"

generate:
    xcodegen generate --quiet

build scheme: generate
    xcodebuild -project Sidepane.xcodeproj -scheme {{scheme}} -configuration Release -destination 'generic/platform=macOS' -derivedDataPath build -quiet build

# Build the MacBook app and open it. The touch makes macOS notice a new icon.
run: (build "Sidepane")
    -osascript -e 'quit app id "io.github.oscnord.sidepane"'
    ditto {{products}}/Sidepane.app /Applications/Sidepane.app
    touch /Applications/Sidepane.app
    open /Applications/Sidepane.app

# Build the iMac app, copy it there and open it
deploy: (build "SidepaneDisplay")
    -{{ssh}} {{host}} "pkill -x 'Sidepane Display'"
    rsync -a --delete -e "{{ssh}}" "{{products}}/Sidepane Display.app" "{{host}}:/Applications/"
    {{ssh}} {{host}} "touch '/Applications/Sidepane Display.app' && open '/Applications/Sidepane Display.app'"

# Build the camera, which needs an Apple developer account, and open its installer
camera: generate
    xcodebuild -project Sidepane.xcodeproj -scheme SidepaneCamera -configuration Release -destination 'platform=macOS' -derivedDataPath build -allowProvisioningUpdates -allowProvisioningDeviceRegistration -quiet CURRENT_PROJECT_VERSION=$(date +%y%m%d.%H%M) build
    -pkill -x "Sidepane Camera"
    ditto "{{products}}/Sidepane Camera.app" "/Applications/Sidepane Camera.app"
    touch "/Applications/Sidepane Camera.app"
    open "/Applications/Sidepane Camera.app"

# Build the driver for the iMac's microphone and install it, which asks for an administrator's password
microphone: (build "SidepaneMicrophone")
    osascript -e "do shell script \"rm -rf '{{driver}}' && ditto '{{justfile_directory()}}/{{products}}/Sidepane Microphone.driver' '{{driver}}' && chown -R root:wheel '{{driver}}' && killall coreaudiod\" with administrator privileges"
