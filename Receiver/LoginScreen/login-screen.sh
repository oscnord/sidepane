#!/bin/sh
# Installs or removes the login screen copy of the app. Runs as root.
set -eu

domain=io.github.oscnord.sidepane.display
folder="/Library/Application Support/Sidepane"
agent="/Library/LaunchAgents/$domain.login.plist"
resources=$(cd "$(dirname "$0")" && pwd)
app=$(cd "$resources/../.." && pwd)

rm -rf "$folder" "$agent"
[ "$1" = install ] || exit 0

mkdir -p "$folder"
ditto "$app" "$folder/Sidepane Display.app"
chown -R root:wheel "$folder"
chmod -R go-w "$folder"

# The login screen has its own settings, so hand over this Mac's identity and the paired MacBook.
user=$(stat -f %Su /dev/console)
sudo -u "$user" -H defaults export "$domain" - | HOME=/var/root defaults import "$domain" -

install -o root -g wheel -m 644 "$folder/Sidepane Display.app/Contents/Resources/login-screen.plist" "$agent"
