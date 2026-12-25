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

## Web app (add it to your Home Screen)

The `web/` folder is the same app as a web app: open it in Safari, tap Share,
then Add to Home Screen, and it opens full screen like any other app. No
Xcode, no re-signing every 7 days, and updates arrive by themselves. Each
person signs in with their email and gets their own wardrobe, saved online.

It uses two free services: **Supabase** (sign-in, the database and the photos)
and **Vercel** (hosting the app and its link). Setup takes about 15 minutes, once.

### 1. Supabase (where her wardrobe is saved)
1. Go to supabase.com, sign up (free), and create a new project. Pick a
   region near you and save the database password somewhere safe.
2. In the project, open **SQL Editor**, click **New query**, paste everything
   from `web/supabase/schema.sql`, and click **Run**. This creates the tables,
   the private photo storage and the rules that keep each wardrobe private.
3. Open **Authentication > Emails > Templates > Magic Link** and replace the
   message body with:
   `Your Ruby's Wardrobe code is {{ .Token }}`
   (the app signs in with a code, because on iPhone a link would open Safari
   instead of the Home Screen app).
4. Open **Project Settings > API** and keep the page open: you need the
   **Project URL** and the **anon public** key in step 2. The anon key is
   meant to be public; the rules from step 2 protect the data.

Free plan notes: 500 MB of data and 1 GB of photos (roughly 2,000 to 4,000
pieces). A free project pauses after a week with nobody using it; if that
happens, open the Supabase dashboard and click Restore. The built-in email
sender allows only a few sign-in codes per hour, which is fine for a couple
of people.

### 2. Vercel (where the app lives, and its link)
1. Go to vercel.com and sign up with your GitHub account (the free Hobby
   plan). Click **Add New > Project** and import `omarbadr99/rubys-wardrobe`.
2. Set **Root Directory** to `web`. Vercel then fills in the rest by itself
   (Framework Preset: Vite, build command `npm run build`, output `dist`).
3. Open **Environment Variables** and add, for Production:
   - `VITE_SUPABASE_URL` = the Project URL from Supabase
   - `VITE_SUPABASE_ANON_KEY` = the anon public key
4. Click **Deploy**.
5. In the project, open **Settings > Environments > Production** and set the
   branch to `claude/lucid-fermat-cp6jx7`, then open **Deployments** and click
   **Redeploy** on the latest one. Without this, Vercel treats the branch as a
   preview: preview links change on every update and ask for a Vercel login,
   so Ruby couldn't open them.
6. Your link is the address shown on the project page, like
   `rubys-wardrobe.vercel.app`. Every push updates it by itself.

### 3. On the iPhone
1. Open the address in **Safari**, sign in with your email and the code.
2. Tap **Share**, then **Add to Home Screen**.
3. Open it from the Home Screen icon from now on.

To bring pieces over from the iPhone app: in the iPhone app, open Settings
and tap Back up now. Then in the web app, open Settings (gear in Looks) and
choose the files from the newest Wardrobe Backup folder (data.json and the
images).

Lifting a piece off its background happens on the phone itself (a free
model, downloaded once, about 40 MB). It takes a few seconds per photo.

### Trying it without an account
`cd web && npm install && VITE_DEMO=1 npm run dev` runs it with everything
kept in memory.
