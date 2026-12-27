#!/bin/sh
# Puts the Bealv branding into jellyfin-web. Runs from the postStart hook, on the
# container's own copy of the web client (fresh at every start).
# usage: apply.sh <branding dir> <jellyfin-web dir>
set -eu
src=$1
web=$2

mkdir -p "$web/bealv"
for f in icon.png banner.png touch-icon.png favicon.png; do
  cp -L "$src/$f" "$web/bealv/$f"
done
cp -L "$src/bealv.css" "$src/bealv.js" "$web/"

# index.html is served no-cache; the hash refreshes both files after a change.
v=$(cat "$web/bealv.css" "$web/bealv.js" | sha256sum | cut -c1-12)
grep -q 'href="bealv.css' "$web/index.html" || sed -i \
  -e "s|</head>|<link href=\"bealv.css?v=$v\" rel=\"stylesheet\"><script src=\"bealv.js?v=$v\"></script></head>|" \
  -e 's|href="touchicon\.[^"]*"|href="bealv/touch-icon.png"|' \
  -e 's|href="favicon\.[^"]*"|href="bealv/favicon.png"|' \
  -e 's|content="touchicon144\.[^"]*"|content="bealv/touch-icon.png"|' \
  -e 's|content="#202020"|content="#1b1424"|' \
  -e 's|content="#333333"|content="#1b1424"|' \
  "$web/index.html"

# Installed web app (PWA)
cat >"$web/manifest.json" <<'EOF'
{
  "name": "Bealv Jellyfin",
  "short_name": "Jellyfin",
  "description": "Bealv media server",
  "lang": "en-US",
  "start_url": "index.html#/home",
  "theme_color": "#1b1424",
  "background_color": "#1b1424",
  "display": "standalone",
  "icons": [
    { "sizes": "180x180", "src": "bealv/touch-icon.png", "type": "image/png" },
    { "sizes": "512x512", "src": "bealv/icon.png", "type": "image/png" }
  ]
}
EOF
