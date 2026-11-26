# Ruby's Wardrobe

A calm, editorial iPhone app for her wardrobe: lift pieces out of photos,
keep a closet and a wishlist, and (in later builds) style looks on a canvas
and plan them on a calendar.

Native SwiftUI, iOS 17 or later, everything stored on the phone.

## What is in this build (phase 1)

- **Closet:** a grid of pieces, category tabs, and search by brand.
  - The colour slider is built from her own colours. The selected colour shows as a tag you can clear.
  - **Filters** (the sliders icon in the search bar): colour, brand, and sort by newest or colour.
- **Add pieces:** + then **Add pieces** opens Photos, where she can pick many at once.
  - Backgrounds are lifted on the phone.
  - The side basket sorts pieces into the closet or the wishlist: hold and drag, tap or drag to send one back, or use **+ All**.
  - **Add details** sets the category, the brand and whether it is wishlist. The colour is detected automatically.
- **Item:** the brand, the piece full size, and the times worn once she has worn it.
  - The pencil opens Edit: Cancel and Delete at the top (Delete asks first), Done at the bottom.
  - Wishlist pieces have **I bought it**.
- **Not yet:** **New look**, **Start a new look** and **Style it** say the canvas is coming. The Looks tab is a placeholder.

## Install without Xcode (Sideloadly)

Every GitHub build also produces `RubysWardrobe.ipa`, an unsigned copy of the app.
1. On github.com, open the repo, then **Actions**, then the latest green run of "iOS build and tests".
2. Scroll down to **Artifacts** and download **RubysWardrobe-ipa**. Unzip it to get `RubysWardrobe.ipa`.
3. On any computer (Windows or Mac), install **Sideloadly** from sideloadly.io.
4. Plug in the iPhone and unlock it. In Sideloadly, choose the phone, drop in the `.ipa`, type your Apple ID and press **Start**.
5. On the phone, turn on **Developer Mode** (Settings → Privacy & Security) if asked. Then trust your Apple ID in **Settings → General → VPN & Device Management**.
6. **Every 7 days:** repeat step 4. Her pieces stay, because the app ID stays the same.

## Install on her iPhone with Xcode (free Apple ID)

You need a Mac with Xcode 16 or later, her iPhone, and a cable.

1. **Add your Apple ID:** in Xcode, open **Settings → Accounts** and add your personal Apple ID.
2. **Get the code:** clone this repository and open `RubysWardrobe.xcodeproj`.
3. **The bundle ID** is already set in `Config/Signing.xcconfig` (`com.omarbadr99.wardrobe`). Leave it as it is, so Xcode and Sideloadly installs are the same app.
4. **Pick your team:** click the blue **RubysWardrobe** project, then the **RubysWardrobe** target, then **Signing & Capabilities**. Choose your **Personal Team**.
5. **Run it:** plug in her iPhone, unlock it and tap **Trust**. Choose the phone at the top of Xcode and press **Run** (▶).
6. **First time only:**
   - On the phone, turn on **Settings → Privacy & Security → Developer Mode** and restart when asked.
   - Then trust your profile in **Settings → General → VPN & Device Management**.
7. **Every 7 days:** plug the phone in and press **Run** again.
   - Her pieces stay, as long as the bundle ID stays the same.
   - After the first time, the phone also works over the same Wi-Fi without the cable.

## Updating to a new build

1. Pull the latest code. In Xcode: **Integrate → Pull**, or `git pull` in Terminal.
2. Press **Run** with her phone connected.

Her pieces are kept.

## For development

- Every push is built and tested on a GitHub macOS runner (`.github/workflows/ios.yml`).
- The source folders are synchronized groups, so new Swift files are picked up without editing the project.
- Signing settings live in `Config/Signing.xcconfig`.
