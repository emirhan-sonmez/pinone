# Release

## CI
- `iOS` workflow: runs on a push to a non-main branch when the commit message contains `[ci]`, or by hand (workflow_dispatch). Runs PinOneKit tests, builds the app, captures demo screenshots.
- `TestFlight` workflow: runs when the commit message contains `[testflight]`, or `gh workflow run TestFlight -R emirhan-sonmez/pinone --ref <branch>`.
- The repo is public, so macOS minutes are free. Pull requests from forks cannot read secrets.

## Signing
- Apple Distribution certificate shared with the owner's other apps.
- Profile: "Pin One AppStore" for `com.emirhansonmez.pinone`. If a capability is added to the App ID, regenerate the profile and update `PROFILE_APP_B64`.
- Secrets: PINONE_TEAM_ID, APP_STORE_CONNECT_KEY_ID, APP_STORE_CONNECT_ISSUER_ID, APP_STORE_CONNECT_KEY_CONTENT, DIST_P12_B64, DIST_P12_PASSWORD, PROFILE_APP_B64.

## Data
- The app talks to `PinOneAPIBaseURL` (Info.plist, set in `project.yml`). The part database is private and is never committed here; the repo only carries `App/Resources/SampleData`, which is also the offline fallback.
