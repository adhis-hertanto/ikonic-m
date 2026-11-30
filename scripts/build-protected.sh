#!/usr/bin/env bash
# Builds a password-protected copy of the site into ./dist using StatiCrypt.
# Usage: STATICRYPT_PASSWORD='...' npm run build:protected
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -z "${STATICRYPT_PASSWORD:-}" ]; then
  echo "STATICRYPT_PASSWORD is not set" >&2
  exit 1
fi

rm -rf dist .build-src
mkdir -p .build-src dist

# Copy only what ships (everything except tooling and VCS files)
tar -cf - \
  --exclude='./.git' --exclude='./.github' --exclude='./node_modules' \
  --exclude='./dist' --exclude='./.build-src' --exclude='./scripts' --exclude='./tools' \
  --exclude='./package.json' --exclude='./package-lock.json' --exclude='./.staticrypt.json' --exclude='./.gitignore' \
  . | tar -xf - -C .build-src

# Keep search engines out
printf 'User-agent: *\nDisallow: /\n' > .build-src/robots.txt
find .build-src -name '*.html' -exec sed -i 's#<head>#<head><meta name="robots" content="noindex,nofollow">#' {} +

# Encrypt every HTML page (same salt + password, so "Remember me" covers all pages)
# (run from inside .build-src so output paths are not prefixed with the folder name)
( cd .build-src && npx staticrypt -r . -d ../dist -c ../.staticrypt.json --short \
  --remember 30 -t ../scripts/password_template.html \
  --template-title "Private preview" \
  --template-instructions "This prototype is private. Enter the password you were given." \
  --template-button "ENTER" \
  --template-color-primary "#5b2a86" \
  --template-color-secondary "#f4f1f7" )

# StatiCrypt nests its output under the input folder's name; lift it up one level
cp -a dist/.build-src/. dist/
rm -rf dist/.build-src
find dist -name '*.html' -exec sed -i 's#<head>#<head><meta name="robots" content="noindex,nofollow">#' {} +

# Non-HTML assets (css, js, images, data) are copied through unchanged
(cd .build-src && find . -type f ! -name '*.html' -print0 | tar --null -T - -cf -) | tar -xf - -C dist
rm -rf .build-src
echo "Built dist/ ($(find dist -name '*.html' | wc -l) encrypted pages)"
