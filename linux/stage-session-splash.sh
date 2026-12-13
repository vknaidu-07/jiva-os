#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
package=${1:?Provide a destination for the splash package}
assets="$package/contents/splash"

install -D -m 0644 "$project_dir/splash/metadata.json" "$package/metadata.json"
install -D -m 0644 "$project_dir/splash/contents/splash/Splash.qml" "$assets/Splash.qml"
install -D -m 0644 "$project_dir/splash/contents/previews/splash.png" "$package/contents/previews/splash.png"
install -m 0644 "$project_dir/plasma/contents/ui/"{Sculpture.qml,ParticleField.js} "$assets/"
install -m 0644 "$project_dir/plasma/contents/fonts/"{Michroma-Regular.ttf,OFL.txt} "$assets/"
