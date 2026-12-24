# RECORD for iOS

One song a day, shared with close friends.

You pick one track, add a note if you like, and post it. Your friends' songs for the day stay locked until you've shared yours. Everything you post becomes a diary you can look back through.

I built RECORD because I wanted a quieter way to share music than Instagram stories. It started as my CS50 final project, a Flask web app, and became my first native iOS app.

## Features

- **One post per day**, with song search, 30-second previews and an optional note
- **Locked daily edition**: friends' songs open after you post yours
- **Diary**: every song you've posted, grouped by month
- **Streaks** that reset when you miss a day
- **Four reactions**: 🔥 ❤️ 😴 💩
- **Friends** by username search or by invite link
- **Apple Music and Spotify links** on posts, plus an optional monthly Spotify playlist
- **Account deletion** inside the app

## Built with

| Part | Technology |
| --- | --- |
| App | Swift, SwiftUI, AVFoundation |
| Backend | Supabase: Postgres, Auth, Storage, Edge Functions (TypeScript) |
| Music data | iTunes Search API, Spotify Web API |
| Tests | Swift Testing |

## Engineering decisions

**The lock lives in the database.** Blurring a song in the app isn't enough, because the data would still reach the phone. Row-level security and the `today_feed()` function hold back friends' song details until you've posted that day.

**One post per day is a database rule.** A unique index on the user and the UTC date enforces it, so two quick taps or two devices can't get around it.

**Streaks are calculated by the server.** They were first written from the phone, which meant they could be faked. A Postgres trigger now owns them, and the app can't edit those columns.

**Signup is atomic.** Creating the account and the profile used to be two requests, and a failure between them left broken accounts. A trigger now creates both together.

**Spotify tokens never reach the phone.** Connecting uses OAuth with PKCE, and an Edge Function exchanges and stores the tokens.

**Errors are visible.** A missing database column once made the diary look empty instead of broken. Failures are now logged, and shown when they affect what someone asked for.

## Project structure

```
RECORD/                 SwiftUI app
RECORDTests/            Streak, month, username and avatar tests
supabase/migrations/    Database schema, security rules and triggers
supabase/functions/     Account deletion and Spotify functions
```

## Run it

1. Open `RECORD.xcodeproj` in Xcode with an iOS 26.5 or later SDK.
2. Choose an iPhone simulator and press **Cmd + R**.
3. Press **Cmd + U** to run the tests.

The app points at my Supabase project. To use your own, apply `supabase/migrations`, deploy `supabase/functions`, set `SPOTIFY_CLIENT_ID` and `SPOTIFY_CLIENT_SECRET` as function secrets, and change the values in `RECORD/Supabase.swift` and `RECORD/SpotifyConnect.swift`.

## Status

A finished personal project, used by a few friends and not published on the App Store.

What I took from it: the hardest part of a social app isn't building it. It's giving a small group a reason to come back tomorrow.
