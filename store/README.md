# Google Play release kit

| What | Where |
| --- | --- |
| App Bundle (`.aab`) | Actions → *Android APK and AAB* → run → artifact `RedlineRiot-aab` |
| Listing text, details, graphics table | [listing.md](listing.md) |
| Data safety, content rating, permissions, release steps | [declarations.md](declarations.md) |
| App icon 512×512, feature graphic 1024×500 | `graphics/` |
| Phone, 7" and 10" tablet screenshots | `screenshots/` |
| Privacy policy page | `docs/privacy.html` → https://upamanyu92.github.io/Road_rash/privacy.html |

## Checklist
1. Signing: the repository already holds the upload key as `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`,
   `ANDROID_KEY_PASSWORD` and `ANDROID_KEYSTORE_PASSWORD`. Keep a backup of the `.jks` outside the repo.
2. Every merge to main builds, numbers (versionCode = 1000 + commit count, so it always rises) and signs the
   bundle, then publishes a GitHub release with the `.aab` attached. Download it from the latest release
   (or from Actions → *Android APK and AAB* → artifact `RedlineRiot-aab`) and upload it under *Production*
   or a closed test track. Compare the signing certificate printed in the build log with Play Console.
3. GitHub Pages serves `main` → `/docs`; open the privacy URL once to confirm it loads.
4. Fill the store listing from `listing.md`, upload the graphics and screenshots, answer the forms from
   `declarations.md`.

Regenerate the images after any visual change:
```
npm run build
node tools/make-icons.mjs
node tools/store-shots.mjs                      # screenshots/
ONLY=bg-sunset node tools/store-shots.mjs /tmp/bg && node tools/make-feature.mjs   # feature graphic
```
