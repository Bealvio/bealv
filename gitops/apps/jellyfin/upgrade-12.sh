#!/bin/sh
# Runs once, before Jellyfin 12 first starts (initContainer of deploy.yaml).
# Jellyfin 12 migrates the database with no way back, and plugins built for
# 10.11 must be gone before that. Any failure keeps Jellyfin from starting, with
# its data still in the 10.11 format.
set -eu
backup=/backup/pre-12
plugins=/config/plugins

if [ ! -e "$backup/.config-done" ]; then
  echo "Backing up /config"
  rm -rf "$backup"
  mkdir -p "$backup"
  cp -a /config "$backup/"
  sync
  touch "$backup/.config-done"
fi

[ -e "$backup/.plugins-done" ] && exit 0

# fetch <plugin dir> <url> <sha256>
fetch() {
  wget -q -O /tmp/plugin.zip "$2"
  echo "$3  /tmp/plugin.zip" | sha256sum -c -
  mkdir -p "/tmp/plugins/$1"
  unzip -q -o /tmp/plugin.zip -d "/tmp/plugins/$1"
}
rm -rf /tmp/plugins
mkdir -p /tmp/plugins "$plugins"

# replace <guid> <plugin dir> <url> <sha256>: only if that plugin was installed
replace() {
  if grep -qs "$1" "$backup"/config/plugins/*/meta.json; then
    fetch "$2" "$3" "$4"
  fi
}

# The original SSO plugin (9p4) is archived and stops at 10.11. This fork keeps
# its GUID, settings file and redirect URLs.
replace 505ce9d1-d916-42fa-86ca-673ef241d7df "SSO Authentication_5.1.1" \
  https://github.com/K0lin/jellyfin-plugin-sso/releases/download/v5.1.1/sso-authentication_5.1.1.zip \
  db126b4763bda3a3754fa2103232fc03ef1bf929cfeda35f2e9af39c875233b1
replace 4fe3201e-d6ae-4f2e-8917-e12bda571281 "Trakt_33.0.0.0" \
  https://repo.jellyfin.org/files/plugin/trakt/trakt_33.0.0.0.zip \
  24bfc26881041d4827f439c26fb640f5a618380e44dfd30d36d41a44fe5ed846
replace 8c5d0e91-4f2a-4b6d-9e3f-1a7c8d9e0f2b "Moonbase_3.2.0.0" \
  https://github.com/Moonfin-Client/Plugin/releases/download/3.2.0/Moonfin.Server-3.2.0.0.zip \
  1483801e320b1bcbe91420e92cb2e903591856329a1c3df8a5f169c554fc712d

fetch "MSFP Federation_0.13.1.0" \
  https://github.com/C0PT3R/jellyfin-plugin-msfp/releases/download/v0.13.1/msfp-federation_0.13.1.0.zip \
  d24a5d030c1c986b012b82efc06bc57aceb45abccadc0a27f035909fc794f412

echo "Plugins removed (settings kept, copies in $backup):"
find "$plugins" -mindepth 1 -maxdepth 1 -type d ! -name configurations -print -exec rm -rf {} +
cp -r /tmp/plugins/. "$plugins/"

# Catalog of the MSFP plugin, for its updates.
system=/config/config/system.xml
if [ -e "$system" ] && ! grep -q jellyfin-plugin-msfp "$system"; then
  repo='<RepositoryInfo><Name>MSFP Federation</Name><Url>https://c0pt3r.github.io/jellyfin-plugin-msfp/manifest.json</Url><Enabled>true</Enabled></RepositoryInfo>'
  sed -i -e "s#<PluginRepositories */>#<PluginRepositories></PluginRepositories>#" \
    -e "s#</PluginRepositories>#$repo</PluginRepositories>#" "$system"
fi
touch "$backup/.plugins-done"
