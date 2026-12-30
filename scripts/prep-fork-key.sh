#!/usr/bin/env bash
# Prepares android/key.jks for the Android Release workflow.
#
# The first run creates the key and stores it, encrypted with SIGNING_PASSWORD,
# on the signing-key branch. Later runs decrypt that same key, because Android
# only installs updates that are signed with the key of the installed app.
set -euo pipefail

readonly BRANCH="signing-key"
readonly ENCRYPTED_KEY="key.jks.gpg"
readonly KEYSTORE="android/key.jks"
readonly MIN_PASSWORD_LENGTH=20

fail() {
  echo "::error::$1"
  exit 1
}

password="${SIGNING_PASSWORD:-}"
if [[ -z "$password" ]]; then
  fail "Add a repository secret named SIGNING_PASSWORD (Settings > Secrets and variables > Actions), then run this workflow again."
fi
if (( ${#password} < MIN_PASSWORD_LENGTH )); then
  fail "SIGNING_PASSWORD must have at least $MIN_PASSWORD_LENGTH characters, because the encrypted key is stored in this repository."
fi

crypt() {
  gpg --batch --yes --quiet --pinentry-mode loopback --passphrase-fd 3 "$@" 3<<<"$password"
}

# Exit code 2 means that the branch does not exist. Anything else is a failure
# that must never lead to a new key replacing the existing one.
status=0
git ls-remote --exit-code --heads origin "refs/heads/$BRANCH" > /dev/null || status=$?

if (( status == 0 )); then
  git fetch --quiet --depth=1 origin "$BRANCH"
  encrypted="$(mktemp)"
  git show "FETCH_HEAD:$ENCRYPTED_KEY" > "$encrypted"
  crypt --output "$KEYSTORE" --decrypt "$encrypted" ||
    fail "Could not decrypt the signing key. Was SIGNING_PASSWORD changed?"
  rm -f "$encrypted"
  echo "Using the existing signing key."
elif (( status == 2 )); then
  STORE_PASS="$password" keytool -genkeypair -noprompt \
    -keystore "$KEYSTORE" -storetype PKCS12 -storepass:env STORE_PASS \
    -alias "$ALIAS" -keyalg RSA -keysize 4096 -validity 36500 \
    -dname "CN=Badge Magic fork release"

  work="$(mktemp -d)"
  crypt --symmetric --cipher-algo AES256 --s2k-digest-algo SHA512 \
    --s2k-count 65011712 --output "$work/$ENCRYPTED_KEY" "$KEYSTORE"

  # A commit without parents keeps the branch free of source code.
  blob="$(git hash-object -w "$work/$ENCRYPTED_KEY")"
  tree="$(printf '100644 blob %s\t%s\n' "$blob" "$ENCRYPTED_KEY" | git mktree)"
  commit="$(git -c user.name="github-actions[bot]" \
    -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit-tree "$tree" -m "chore: Store the encrypted signing key")"
  git push origin "$commit:refs/heads/$BRANCH"
  rm -rf "$work"
  echo "Created a new signing key."
else
  fail "Could not check whether a signing key already exists."
fi
