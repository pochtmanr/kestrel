# fastlane: Kastrel Wallet store listing and release build

App Store metadata, screenshots and the release build for `com.simnetiq.kestrel` ("Kastrel –
Self-Custody Wallet", Simnetiq Ltd; "Kestrel" is the code name). No lane submits for review or
releases (`submit_for_review: false`, `automatic_release: false`): a person presses Submit in App
Store Connect. Run the lanes from the repo root.

> The app record must exist in App Store Connect first (bundle ID `com.simnetiq.kestrel`, name
> "Kastrel – Self-Custody Wallet"); every upload lane fails until it does.

## Lanes

| Lane | What it does |
|---|---|
| `fastlane ios release` | the whole upload: `build_release`, `upload_build`, `upload_metadata`, `upload_screenshots`. Refuses to start without the reviewer contact files |
| `fastlane ios build_release` | archives the Release build and exports a signed App Store `.ipa` to `build/release/`. Uploads nothing |
| `fastlane ios upload_build` | uploads that `.ipa`. No metadata, no submission |
| `fastlane ios upload_metadata` | everything in `metadata/`: name, subtitle, description, keywords, promo text, release notes, URLs, copyright, category, review notes. No screenshots |
| `fastlane ios upload_release_text` | only promotional text + release notes (`metadata-release-text/`, symlinks into `metadata/`) |
| `fastlane ios upload_screenshots` | iPhone 6.9″ + iPad 13″ from `screenshots/<locale>/`; replaces the sets of every locale on disk |
| `fastlane ios upload_duo_screenshots` | iPhone Duo from `screenshots-duo/<locale>/` via Spaceship (display type `APP_IPHONE_DUO`) |
| `fastlane ios download_metadata` | pulls the live/edit metadata into `metadata-downloaded/` (set `DOWNLOAD_PATH=fastlane/metadata` to overwrite) |

Screenshots come from `screenshot-studio/` (see its README): export, then `scripts/collect.sh` fills
`screenshots/` and `screenshots-duo/`.

## Environment

| Variable | Needed by | |
|---|---|---|
| `ASC_KEY_ID` | all | App Store Connect API key ID |
| `ASC_ISSUER_ID` | all | API key issuer ID |
| `ASC_KEY_FILEPATH` | all | path to the `.p8`, kept outside the repo |
| `ASC_APP_VERSION` | all except `download_metadata` | the version record in App Store Connect, e.g. `1.0.0` |
| `SKIP_RELEASE_NOTES` | `upload_metadata`, `release` | `1` for an app's first version: uploads the metadata without `release_notes.txt` |
| `IPA_PATH` | `upload_build` | default `build/release/Kestrel.ipa` |
| `SCREENSHOTS_PATH` | `upload_screenshots` | default `fastlane/screenshots` |
| `DUO_PATH` | `upload_duo_screenshots` | default `fastlane/screenshots-duo` |

**The `ASC_APP_VERSION` gotcha:** deliver matches the *version record name* in App Store Connect,
which is not always `MARKETING_VERSION` (a 1.0.1 build can ship in a record named "1.0"). There is
no default on purpose: a stale default silently writes text or screenshots to the wrong, possibly
already released, version. Check the record before every upload.

## Before the first upload

- The support, privacy and marketing URLs point at kastrel.xyz. Check that those pages answer over
  HTTPS before submitting: App Review opens them.
- Add the reviewer's contact to `metadata/review_information/`: `first_name.txt`, `last_name.txt`,
  `phone_number.txt` (with country code) and `email_address.txt`.
- App Store Connect does not allow "What's New" on an app's first version: run the 1.0.0 upload with
  `SKIP_RELEASE_NOTES=1`.
- Signing is automatic. `build_release` passes the API key to `xcodebuild`, which creates the
  distribution certificate and the profiles for the app and the widget (both use the app group) if
  they are missing. The key needs the Admin or App Manager role with access to certificates.
- Age rating, App Privacy answers and the list of countries are set by hand in App Store Connect.

## Adding a locale

1. Create `metadata/<locale>/` with the same files as `en-US/` (the studio derives its locale list from
   these folder names).
2. Write `screenshot-studio/copy/<locale>.json`.
3. Add the locale to `metadata-release-text/` if release text should go up separately.

Translations are written by hand by a person. Never generate them with a script, a translation
service or an LLM API.
