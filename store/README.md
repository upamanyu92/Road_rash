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
1. Create the upload key: `android/make-keystore.sh`, then add the three repository secrets it prints
   (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEYSTORE_PASSWORD`). Back the `.jks` up outside the repo.
2. Run the workflow, download `RedlineRiot-aab`, upload it under *Production* (or a closed test track).
3. Turn on GitHub Pages for `main` → `/docs` and open the privacy URL once to confirm it loads.
4. Fill the store listing from `listing.md`, upload the graphics, answer the forms from `declarations.md`.

Regenerate the images after any visual change:
```
npm run build
node tools/make-icons.mjs
node tools/store-shots.mjs                      # screenshots/
ONLY=bg-sunset node tools/store-shots.mjs /tmp/bg && node tools/make-feature.mjs   # feature graphic
```
