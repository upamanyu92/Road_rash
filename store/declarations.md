# Play Console declarations – answers for Redline Riot

Answers that match what the app really does (no internet permission, no SDKs, no accounts).
Re-check them if you add ads, analytics, online play or purchases.

## App content → Privacy policy
`https://upamanyu92.github.io/Road_rash/privacy.html` (needs GitHub Pages on the `/docs` folder of `main`).

## App content → Ads
No, the app does not contain ads.

## App content → App access
All functionality is available without special access. No login.

## App content → Data safety
- Does the app collect or share any required user data types? **No.**
- Is all of the user data collected by your app encrypted in transit? Not applicable (nothing is collected or transmitted off the device).
- Do you provide a way for users to request data deletion? Not applicable (no data is collected; save data is deleted by uninstalling).

Why "No": the save game stays in the app's private storage, the app has no internet permission, and the
only data that leaves the phone is Bluetooth traffic to other phones in a race you chose to host or join
(player name and race state, never stored, never sent to a server). My reading of Google's definition is that data which never leaves the device, or goes only to other
phones at the user's request, is not "collected". Check this against Play's current Data safety help text
when you fill the form in; it is the one answer I could not verify.

## App content → Advertising ID
No, the app does not use an advertising ID.

## App content → Government apps / Financial features / Health apps
No / none / none.

## App content → Target audience and content
Target age groups: **13–15, 16–17, 18 and over** (not under 13). Do not select "appeals to children".

## Content rating questionnaire (IARC)
Category: *Game*. Answer honestly; these are the facts to answer from:
- Violence: yes. Cartoon-style, human-like riders hit each other with fists, kicks, chains, bats and blades and
  are knocked off or "taken out"; no blood, gore or dismemberment; vehicle crashes.
- Realistic violence against human characters with weapons is present, so expect roughly **Teen / PEGI 12–16**.
- Sexual content, nudity: none. Profanity: none. Controlled substances: none. Gambling: none (no real or simulated gambling).
- Users can interact: yes, over Bluetooth only, with a name the player types. No chat, no sharing of location.
- Shares user location: no. Allows purchases: no. Unrestricted web access: no.

## Permissions (Play may ask you to justify these)
| Permission | Why |
| --- | --- |
| `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN` (never for location), `BLUETOOTH_ADVERTISE` | Android 12+: host, find and join local 2–4 player races |
| `BLUETOOTH`, `BLUETOOTH_ADMIN` (max SDK 30) | Same, on Android 11 and older |
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` (max SDK 30) | Android 11 and older only: the system refuses to list nearby Bluetooth devices without it. The app never reads the location. |

| `VIBRATE` | Short vibrations for hits, crashes and button presses; can be turned off in the settings |

Core functionality (single-player racing) does not need any of them.

## Release
- Minimum SDK **24** (Android 7.0), target SDK **36** (Android 16).
- Upload the `.aab` from the *Android APK and AAB* workflow (`RedlineRiot-aab` artifact), signed with your upload key.
- Choose *Google-managed app signing* when Play Console offers it for the first upload.
- New personal developer accounts may have to run a closed test (a minimum number of testers for 14 days)
  before Production is offered; Play Console shows the current requirement under *Testing*. If so, upload
  the same bundle to a closed testing track first.
