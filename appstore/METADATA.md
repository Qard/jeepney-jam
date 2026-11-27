# Jeepney Jam — App Store Connect Metadata

Ready-to-paste copy and checklist for App Store Connect (`com.stephenbelanger.jeepneyjam`, Version `1.0.0`, Universal iPhone & iPad).

---

## App Information
- **Name:** `Jeepney Jam`
- **Subtitle (30 chars max):** `No-Brakes Arcade Drift Rush` *(27 chars)*
- **Bundle ID:** `com.stephenbelanger.jeepneyjam`
- **SKU:** `jeepney-jam-ios-001`
- **Primary Category:** `Games` → Subcategory: `Arcade`
- **Secondary Category:** `Games` → Subcategory: `Racing`
- **Price:** Free *(or Paid — your choice)*
- **Content Rights:** Does not contain, show, or access third-party content.

---

## Promotional Text (170 chars max — editable anytime without a new build)
`Your accelerator is stuck flat out and the brakes are gone! Swing the open back of your Manila jeepney to scoop riders, fling them into doorways, and race to ₱500.` *(165 chars)*

---

## Description (4,000 chars max)
Your jeepney's accelerator is stuck flat out and there are no brakes!

Tear through vibrant, cel-shaded Philippine streets in **Jeepney Jam** — a fast, comic-book arcade driving game built around one outrageous trick: swinging the open back end of your jeepney out sideways to scoop up waiting passengers and fling them right through their destination doorways!

**THREE DISTINCT ROUTES**
- **Town:** Classic bustling neighborhood streets with sari-sari stores, trikes, and weaving same-way traffic.
- **Island:** Winding coastal highway with karst cliffs, palm-lined surf coves, and beachfront vibes.
- **City:** Wide four-lane skyline avenue with two-way traffic, stoplights, double fares, and double stakes.

**ANY TIME OF DAY**
Swipe through Dawn, Day, Golden Sunset, Dusk, and Neon Night right from the title screen — each with its own dynamic sky, lighting, and glowing city windows.

**PLAY YOUR WAY**
- **Tilt Steering or Wide Touch Slider:** Steer naturally by tilting your iPhone or iPad, or switch to the precision on-screen slider in the pause menu.
- **Swipe-and-Hold Rear Swing:** Flick the tail out to scoop passengers off the curb and time the release on the drop-off dial for Perfect tips.
- **Tap to Honk:** Blast the classic jeepney horn to scatter nearby traffic out of your path.
- **Auto-Steer Toggle & Gamepad Support:** Play chill with road-following auto-steer, go full manual for higher mastery, or pair a Bluetooth controller.

Race to **₱500** as fast as you can, unlock your best times for every route and mode, and pull into your home yard for a well-earned afternoon nap!

---

## Keywords (100 chars max, comma-separated, no spaces after commas)
`jeepney,arcade,driving,drift,philippines,manila,racing,cel shaded,comic,crazy,taxi,offline,indie` *(96 chars)*

---

## URLs (Required by Apple)
- **Marketing URL:** `https://qard.github.io/jeepney-jam/`
- **Privacy Policy URL:** `https://qard.github.io/jeepney-jam/privacy.html`
- **Support URL:** `https://qard.github.io/jeepney-jam/support.html`

---

## App Privacy Questionnaire
- **Do you or your third-party partners collect data from this app?** → **No, we do not collect data from this app.**
- All high scores, route selections, and steering preferences are stored strictly locally on-device (`user://`). No analytics, no ads, no tracking, no network requests.

---

## Age Rating Questionnaire
- Cartoon or Fantasy Violence: **Infrequent/Mild** *(slapstick comic crashes, "KRASH!" stamps, flinging cartoon passengers)*
- All other categories: **None**
- Expected rating: **9+** (or **12+** depending on regional storefront).

---

## Export Compliance
- `ITSAppUsesNonExemptEncryption` is already set to `false` in `Info.plist` — no encryption documentation needed.

---

## App Review Notes (Optional, Helpful for Faster Approval)
> Jeepney Jam is a completely offline single-player arcade driving game with no accounts, no in-app purchases, and no network calls. On launch, tap PLAY to enter the skippable autopilot tutorial (tap SKIP in the top-right corner at any time to jump straight into driving). Both Tilt Steering and an on-screen Touch Slider can be toggled from the Pause menu (top-left pause icon).

---

## Screenshots Included
- `appstore/screenshots/iphone_6.9/` — 5 landscape screenshots at **2868 × 1320 px** (6.9" iPhone Display)
- `appstore/screenshots/ipad_13/` — 5 landscape screenshots at **2752 × 2064 px** (13" iPad Display)

## GitHub release workflow

Publish a stable GitHub release tagged `vMAJOR.MINOR.PATCH` to build, upload, and submit it for App Review. The App Store release itself is manual after approval. Update `fastlane/metadata/` and the screenshots in this directory before publishing the tag.

If Apple already received the build, run **Submit iOS release** manually from `main` with its App Store version and build number. GitHub Actions records both values in the original run summary.

The `app-store` GitHub environment uses `ASC_KEY_ID`, `ASC_ISSUER_ID`, and `ASC_KEY_BASE64` for App Store Connect. Signing uses `IOS_DISTRIBUTION_P12`, `IOS_DISTRIBUTION_P12_PASSWORD`, and `IOS_APP_STORE_PROFILE`. Store the binary key, certificate, and provisioning profile as base64. Complete the app-level privacy and age rating questionnaires and review contact information in App Store Connect before the first submission.
