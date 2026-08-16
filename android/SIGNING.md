# Signing the Android build

Google Play refuses anything signed with the debug key. This is the one step
that needs a human: a password only you should know, and a file that must
outlive this laptop.

Everything else is already wired — `app/build.gradle.kts` reads
`android/key.properties` if it exists and falls back to debug signing if it does
not, so a fresh clone and CI keep working untouched.

## 1. Create the upload key

Run this from anywhere. It asks for a password twice, then a few identity
questions — only the first (name) is worth filling in properly.

```bash
keytool -genkey -v \
  -keystore ~/practice-tracker-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

Use **one password for both prompts**. Two different ones work but buy nothing
and are twice as easy to lose.

## 2. Point the build at it

Create `android/key.properties` — it is git-ignored, so it stays on this
machine:

```properties
storePassword=THE_PASSWORD_YOU_JUST_CHOSE
keyPassword=THE_SAME_PASSWORD
keyAlias=upload
storeFile=/Users/YOUR_USER/practice-tracker-upload.jks
```

Then:

```bash
flutter build appbundle --release
```

## 3. Verify it is actually signed with your key

Do not skip this. A bundle signed with the debug key builds perfectly and is
rejected at upload, after the wait.

```bash
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

The owner line must show what you typed in step 1, **not** `CN=Android Debug`.

## 4. Back the keystore up, today

Losing `practice-tracker-upload.jks` or its password means you cannot ship an
update to your own app. The recovery is a key reset request to Google, and
failing that, a new listing under a new package name — a new app, with none of
the reviews or installs.

Put a copy somewhere that survives this laptop: a password manager, an encrypted
archive in cloud storage. The password goes with it, and not in this repo.

Turn on **Play App Signing** when creating the listing. Google then holds the
key that actually signs what users download, and yours becomes only the upload
key — which *can* be reset if it is ever lost. Without it, your key is the only
one that exists.
