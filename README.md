# TuneFlow — Spotify-Style YouTube Music Player (Flutter APK)

A sleek Spotify-dark (`#121212` + `#1DB954`) Android music player built with **Flutter**, connecting to your **Google / YouTube account** via the official **YouTube Data API v3** and **YouTube IFrame Player API**.

---

## Features Included

- **Google Sign-In & YouTube Sync** — Log in with your Google account to sync your YouTube Liked Videos, Playlists, and Subscribed Channels.
- **Spotify Dark UI** — Bottom navigation (`Home`, `Search`, `Library`), filter chips, quick-pick grid, and horizontal carousels.
- **Persistent Mini Player & Now Playing Screen** — Single persistent YouTube player keeps audio playing across tabs. Toggle smoothly between **Album Art** and **Video** modes without reloading.
- **Notification & Lock-Screen Media Controls** — Powered by `audio_service` with Play/Pause, Next, Previous, and Stop controls.
- **Spotify-Style Search + Direct YouTube URL** — Search music via YouTube Data API v3, search cached library offline, or paste any `youtube.com` / `youtu.be` URL directly to play immediately.
- **Synced Lyrics (LRCLIB)** — Real-time scrolling LRC lyrics with tap-to-seek and plain lyrics fallback (no API key required!).
- **Custom Local Playlists & Favorites** — Create playlists with custom colors, add/remove tracks, and save Favorites locally.
- **Queue (Up Next), Shuffle & Repeat** — Reorderable queue with drag-and-drop, swipe-to-remove, Shuffle, Repeat Off / All / One.
- **Sleep Timer** — Pause automatically after 10, 15, 30, 45, 60 minutes, or at the end of the current track.
- **Recently Played History & Offline Metadata Cache** — Playlists, liked videos, subscriptions, favorites, and listening history are cached locally so browsing works offline.
- **Equalizer & Audio Settings** — One-tap shortcut to the Android System Equalizer, playback speed (`0.5x`–`2.0x`), volume slider, and autoplay controls.
- **Share Song Links** — Share `youtu.be` links directly to any app.
- **Starter Mix Out of the Box** — Includes embeddable starter tracks so you can test playback, lyrics, queue, and playlists right after installing!

---

## Download APK

Head to the **[Releases](../../releases)** tab (or **Actions → Build TuneFlow APK**) to download the latest `TuneFlow-v1.0.0.apk`.

---

## Google Sign-In & YouTube Data API v3 Setup

To enable syncing your personal Google/YouTube account on your own APK build:

1. Go to [Google Cloud Console](https://console.cloud.google.com/) and create a project.
2. Under **APIs & Services → Library**, enable **YouTube Data API v3**.
3. Under **OAuth consent screen**, configure your app and add the scope:
   ```
   https://www.googleapis.com/auth/youtube.readonly
   ```
   Add your Google email under **Test users** (while app is in Testing mode).
4. Under **Credentials → Create Credentials → OAuth client ID**:
   - Application type: **Android**
   - Package name: `com.tahmid.tuneflow`
   - SHA-1 certificate fingerprint: run `keytool -list -v -keystore <your-keystore>` (or use debug keystore SHA-1 if testing a debug build).
5. *(Optional, for Search without Sign-In)* Under **Credentials → Create Credentials → API key**, create a YouTube Data API v3 key and paste it inside **TuneFlow → Settings → YouTube Data API v3 Key**.

> **Note:** Playback uses the official embedded YouTube IFrame Player API in compliance with YouTube's embed model. Some videos whose uploaders disable third-party embedding may show an error with an **Open on YouTube** button.

---

## Tech Stack

- **Flutter** (`3.29.3`) & **Provider**
- **`youtube_player_iframe`** — Official YouTube IFrame Player wrapper
- **`google_sign_in`** — Google OAuth 2.0 login
- **`audio_service`** — Android foreground media notification & lock-screen controls
- **`http`** — YouTube Data API v3 & LRCLIB synced lyrics
- **`shared_preferences`** — Local persistence & offline metadata cache
- **`cached_network_image`**, **`share_plus`**, **`android_intent_plus`**, **`url_launcher`**
- **GitHub Actions** — Automated release APK build & publishing
