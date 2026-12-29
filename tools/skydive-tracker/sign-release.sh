#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
umask 077
[[ "${RUNNER_ENVIRONMENT:-}" == github-hosted && "${GITHUB_ACTIONS:-}" == true ]] || exit 1

: "${SIGNING_SECRET_ID:?Missing signing credential reference}"
: "${SIGNING_CERT_SHA256:?Missing signing certificate fingerprint}"
: "${ASC_KEY_ID:?Missing App Store Connect key ID}"
: "${ASC_ISSUER_ID:?Missing App Store Connect issuer ID}"
: "${ASC_PRIVATE_KEY:?Missing App Store Connect private key}"
team=B7FVJF5XJX
expected_cert=$(printf '%s' "$SIGNING_CERT_SHA256" | tr -d ': ' | tr '[:lower:]' '[:upper:]')
[[ "$expected_cert" =~ ^[0-9A-F]{64}$ ]] || {
  echo "The configured signing certificate fingerprint is not a SHA-256 digest." >&2
  exit 1
}
app="build/Skydive Tracker.app"
work=$(mktemp -d)
keychain="$work/release.keychain-db"
cleanup() {
  security delete-keychain "$keychain" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT
printf '%s\n' "$ASC_PRIVATE_KEY" > "$work/AuthKey.p8"
unset ASC_PRIVATE_KEY
openssl pkey -in "$work/AuthKey.p8" -passin pass: -noout

ditto -x -k build/input.zip build
cmp resources/Info.plist "$app/Contents/Info.plist"
cmp resources/Tracker.icns "$app/Contents/Resources/Tracker.icns"
cmp resources/Mint.svg "$app/Contents/Resources/Mint.svg"
cmp resources/linkedin.svg "$app/Contents/Resources/linkedin.svg"
cmp resources/x.svg "$app/Contents/Resources/x.svg"
codesign --verify --deep --strict "$app"
for arch in arm64 x86_64; do
  lipo "$app/Contents/MacOS/SkydiveTracker" -verify_arch "$arch"
done

aws secretsmanager get-secret-value --secret-id "$SIGNING_SECRET_ID" \
  --query SecretString --output text > "$work/credential.json"
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
jq -er '.certB64 | strings | select(length > 0)' "$work/credential.json" | base64 -D > "$work/identity.p12"
password=$(jq -er '.certPassword | strings | select(length > 0)' "$work/credential.json")
keychain_password=$(openssl rand -hex 32)
security create-keychain -p "$keychain_password" "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
# codesign also searches the user keychain list on this ephemeral runner.
existing=()
while IFS= read -r entry; do
  entry="${entry#"${entry%%[![:space:]]*}"}"
  existing+=("${entry//\"/}")
done < <(security list-keychains -d user)
security list-keychains -d user -s "$keychain" "${existing[@]}"
security import "$work/identity.p12" -k "$keychain" -P "$password" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$keychain_password" "$keychain" >/dev/null
rm "$work/identity.p12" "$work/credential.json"
unset password keychain_password
identity=$(security find-identity -v -p codesigning "$keychain" |
  awk -v team="$team" '/Developer ID Application:/ && index($0, "(" team ")") {print $2}')
[[ "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] || {
  echo "Expected one valid Developer ID Application identity for the release team." >&2
  exit 1
}
imported_cert=$(security find-certificate -a -Z "$keychain" |
  awk -v identity="$identity" '/^SHA-256 hash:/ {sha256 = $3}
    /^SHA-1 hash:/ && toupper($3) == toupper(identity) {print toupper(sha256)}')
[[ "$imported_cert" == "$expected_cert" ]] || {
  echo "The imported Developer ID certificate is not the one configured for this release." >&2
  exit 1
}
codesign --force --timestamp --options runtime --sign "$identity" --keychain "$keychain" "$app"
security delete-keychain "$keychain"
codesign --verify --strict --deep "$app"

ditto -c -k --keepParent "$app" "$work/submission.zip"
xcrun notarytool submit "$work/submission.zip" --key "$work/AuthKey.p8" \
  --key-id "$ASC_KEY_ID" --issuer "$ASC_ISSUER_ID" --wait --timeout 35m \
  --output-format json > "$work/result.json"
jq '{id, status}' "$work/result.json"
jq -e '.status == "Accepted"' "$work/result.json" >/dev/null
xcrun stapler staple "$app"
xcrun stapler validate "$app"
