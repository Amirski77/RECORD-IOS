# Does everything work?

Run through this on the simulator, then once on a real iPhone.
Write PASS or FAIL next to each line. Fix fails one at a time.

Use a test account, never your real one, for anything marked (test account).

Last run: 24 December 2026, iPhone 17 Pro simulator, iOS 26.5.

- **PASS**: checked in the real app.
- **PASS (practice server)**: checked in a copy of the app that talks to a fake server on the Mac.
  The app does its part. The real server still has to be checked.
- **PARTLY** and **NOT TESTED**: the line says what is missing.

Nothing here has been run on a real iPhone yet.

## Start
- [x] Builds with no errors, and all tests pass: **PASS** (32 of 32 tests)
- [x] First open of the day plays the opening, and the record lands exactly on the Today record (no jump): **PASS**
- [x] Second open the same day skips it: **PASS**
- [x] Tapping during the opening skips it: **PASS**
- [x] With Reduce Motion on, it only fades: **PASS**

## Account
- [x] Sign up (test account): **PASS (practice server)**
- [x] Wrong password shows a clear message: **PASS (practice server)**
- [x] Sign out, then log in again: **PASS (practice server)**
- [x] Delete account (test account): **PASS (practice server)**

## Post
- [x] The big record opens search: **PASS**
- [x] Search with a normal word, a nonsense word, and no internet: **PASS** for both words.
      No internet is **PASS (practice server)**: the failure was faked, not real airplane mode
- [x] Preview plays, and stops when you leave the page: **PASS (practice server)**. Nobody has listened to the sound yet
- [x] Post with a note, and without one: **PASS (practice server)**
- [x] Posting twice in one day is refused with a clear message: **PASS (practice server)**
- [x] After posting, your cover shows in the tab bar: **PASS (practice server)**

## Today
- [x] Swipe through friends' songs: **PASS (practice server)**
- [x] Play: the cover becomes a record and spins. Pause: it turns upright, then square: **PASS (practice server)**
- [x] React, switch the reaction, remove it: **PASS (practice server)**
- [ ] Spotify and Apple Music buttons open the right song: **PARTLY**. Apple Music opens the right song.
      Spotify opens, and the lookup gave the right track for the 2 songs tried. Not tried with the Spotify app installed
- [x] Tapping a friend opens their diary: **PASS (practice server)**

## Diary
- [x] Add a profile photo from the camera roll (a HEIC photo taken on an iPhone): **PASS (practice server)**, with a HEIC file on the simulator
- [x] Close the app fully, open it: the photo is still there: **PASS (practice server)**
- [x] Change the photo, pick the same photo twice, delete the photo: **PASS (practice server)**
- [x] Tap a day, tap it again to close: **PASS (practice server)**
- [x] Show as list, show as calendar: **PASS (practice server)**

## Friends
- [x] Find someone, send a request, accept it, decline one: **PASS (practice server)**
- [x] Remove a friend by swiping: **PASS (practice server)**. It failed first, and is fixed
- [ ] Invite link opens the app and connects both people: **PARTLY**. The code connects both people (practice server).
      Tapping a real link is not tested

## Settings
- [ ] Connect Spotify, disconnect it: **NOT TESTED**. The server part is not deployed. Cancelling the sign-in shows no error
- [x] Save an Apple Music link: **PASS (practice server)**
- [ ] Invite a friend opens the share sheet: **PARTLY**. It opens from Friends. The row in Settings was not tapped

## Fixed on 24 December
All eight were checked on screen in the practice copy.
- [x] Play button is a dark circle with a white triangle, clear on a light cover: **PASS**
- [x] The tab bar hides while the keyboard is open, and comes back after: **PASS**
- [x] The tab bar never covers the reactions, even under a very long note: **PASS**
- [x] Cancelling Spotify sign-in shows no error: **PASS**
- [x] Settings says to go back and open the page again, and that works: **PASS**
- [x] Search with no internet says there is no connection: **PASS** (faked failure)
- [x] Empty Diary shows the sleeping eye. It breathes, and stays still with Reduce Motion: **PASS**
- [x] The opening is a clean pink line while the label is thin: **PASS**

## Still open
- [ ] Friends: with enough people, the last row sits behind the tab bar and can't be scrolled clear of it: **FAIL**
