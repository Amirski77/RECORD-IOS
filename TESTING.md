# Does everything work?

Run through this on the simulator, then once on a real iPhone.
Write PASS or FAIL next to each line. Fix fails one at a time.

Use a test account, never your real one, for anything marked (test account).

Last run: 26 December 2026 for "Login page", "Sign in with Apple and usernames" and the automatic tests,
24 December for the rest.
iPhone 17 Pro simulator, iOS 26.5.

- **PASS**: checked in the real app.
- **PASS (real server)**: checked in the real app, logged in with the test account.
- **PASS (practice server)**: checked in a copy of the app that talks to a fake server on the Mac.
  The app does its part. The real server still has to be checked.
- **PARTLY** and **NOT TESTED**: the line says what is missing.

The first run on a real iPhone was on 24 December. It found the four problems at the bottom of this list.
The other lines have not been marked for the iPhone yet.

## Start
- [x] Builds with no errors, and all tests pass: **PASS** (57 of 57 tests)
- [x] First open of the day plays the opening, and the record lands exactly on the Today record (no jump): **PASS**
- [x] Second open the same day skips it: **PASS**
- [x] Tapping during the opening skips it: **PASS**
- [x] With Reduce Motion on, it only fades: **PASS**

## Release version (26 December 2026)
- [x] The release archive builds and is signed. It holds no preview, sample or test code: **PASS**
- [x] The release version opens on iOS 26.5 and shows Today, Diary and Friends: **PASS (real server)**
- [ ] Runs on iOS 26.0: **PARTLY**. It builds for 26.0 with no errors, but was only run on 26.5
- [ ] Upload to TestFlight: **NOT TESTED**

## Account
- [x] Wrong password shows a clear message: **PASS (practice server)**
- [x] Sign out, then log in again: **PASS (practice server)**
- [x] Delete account (test account): **PASS (practice server)**

## Login page
Checked on an iPhone 13 Pro and an iPhone SE simulator, with the practice server.
- [x] The drawing rocks slowly. Both faces and the heart stay on screen, and no square shows around it: **PASS**
- [x] Everything fits on the iPhone SE. With the largest text the buttons stay in place and the rest scrolls: **PASS**
- [x] "Log in with email" opens the email page, and the arrow goes back: **PASS**
- [x] A wrong password shows a message, with "Log in" still in view on the iPhone SE: **PASS**
- [x] Logging in with email turns the drawing once while the page fades into the app, in under a second.
      The opening does not play after it: **PASS**
- [x] Someone without a username gets the same turn, into "Choose a username": **PASS**
- [x] With Reduce Motion on, the drawing stands still and the page only fades: **PASS**
- [x] VoiceOver names are right, and the login page can't be reached behind the email page: **PASS** for the names.
      Not tried with VoiceOver switched on
- [ ] The rocking and the turn are smooth on a real iPhone: **NOT TESTED**. In the simulator the rocking dropped no frames
- [ ] The turn after Continue with Apple: **NOT TESTED**. It needs a real Apple Account

## Sign in with Apple and usernames
To do on a real iPhone. The simulator has no Apple Account, so none of this has been tried yet.
- [ ] Continue with Apple logs in, and someone new sees "Choose a username": **NOT TESTED**
- [ ] Closing Apple's sheet shows no error: **NOT TESTED** on screen. An automatic test covers the rule
- [ ] Log out, then Continue with Apple again: straight into the app, no username page: **NOT TESTED**
- [ ] An Apple Account with the same email as an old RECORD account opens the old account: **NOT TESTED**

Checked with an email login that has no profile, which takes the same path after Apple's sheet.
- [x] The Apple button opens Apple's prompt: **PASS**. With no Apple Account on the phone, a clear message
- [x] "Choose a username" shows before anything else: **PASS (practice server)**
- [x] A taken name in other capitals is refused with a clear message: **PASS (practice server)**
- [x] Close the app on that page, open it: the page is back: **PASS (practice server)**
- [x] Log out from that page: **PASS (practice server)**
- [x] A broken server shows "Can't reach RECORD", never the username page: **PASS (practice server)**
- [x] A server that hangs shows it after 10 seconds, and a late answer still counts: **PASS (practice server)**
- [x] An invite opened before logging in connects both people after the username, even if the app was closed in between.
      The popup waits for the opening to finish: **PASS (practice server)**. Not tried with a real link
- [x] Someone already logged in gets straight into the app after the update: **PASS (real server)**
- [x] The database refuses a profile for someone else, or without logging in: **PASS** in a copy of the database on the Mac.
      The live rules were read and are the same
- [x] The database refuses a made-up streak in a new profile: **PASS** in the copy. The same change is on the live
      database, where signed-in people can now insert only their id and username

## Post
- [x] The big record opens search: **PASS**
- [x] Search with a normal word, a nonsense word, and no internet: **PASS** for both words.
      No internet is **PASS (practice server)**: the failure was faked, not real airplane mode
- [x] Preview plays, and stops when you leave the page: **PASS (practice server)**. On the real server it plays;
      stopping was not checked again. Nobody has listened to the sound yet
- [x] Post with a note, and without one: with a note **PASS (real server)**, without one **PASS (practice server)**
- [x] Posting twice in one day is refused with a clear message: **PASS (real server)**.
      After posting the app hides search, so this used a temporary build that keeps it open.
      The server also refused when the app's own check was switched off
- [x] After posting, your cover shows in the tab bar: **PASS (real server)**

## Today
- [x] Swipe through friends' songs: **PASS (practice server)**
- [x] Play: the cover becomes a record and spins. Pause: it turns upright, then square: **PASS (practice server)**.
      Spinning also checked on the real server
- [x] React, switch the reaction, remove it: **PASS (practice server)**
- [ ] Spotify and Apple Music buttons open the right song: **PARTLY**. Apple Music opens the right song.
      Spotify opens, and the lookup gave the right track for the 2 songs tried. Not tried with the Spotify app installed
- [x] Tapping a friend opens their diary: **PASS (practice server)**

## Diary
- [x] Add a profile photo from the camera roll (a HEIC photo taken on an iPhone): **PASS (real server)** with a photo from the simulator.
      A HEIC file passed on the practice server
- [x] Close the app fully, open it: the photo is still there: **PASS (real server)**
- [x] Change the photo, pick the same photo twice, delete the photo: **PASS (real server)** for change, delete,
      and adding the same photo again after deleting it. Picking it twice in a row: **PASS (practice server)**
- [x] Tap a day, tap it again to close: **PASS (practice server)**
- [x] Show as list, show as calendar: **PASS (practice server)**

## Friends
- [x] Find someone, send a request, accept it, decline one: **PASS (practice server)**
- [x] Remove a friend by swiping: **PASS (practice server)**. It failed first, and is fixed
- [ ] Invite link opens the app and connects both people: **PARTLY**. The code connects both people (practice server).
      Tapping a real link is not tested

## Settings
- [ ] Connect Spotify, disconnect it: **PARTLY**. Connecting is **PASS (real server)**, and cancelling shows no error.
      Disconnecting is not tested
- [ ] Monthly playlist: **PARTLY**. Creating it from the Diary, and updating it without making a second one: **PASS (real server)**.
      It shows in the owner's Spotify app on a real iPhone, with the right name and song, and it is private.
      Still to check: that a new post adds itself
- [x] Save an Apple Music link: **PASS (practice server)**
- [ ] Invite a friend opens the share sheet: **PARTLY**. It opens from Friends. The row in Settings was not tapped

## Fixed on 24 December
Checked on screen in the practice copy.
- [x] Play button is a dark circle with a white triangle, clear on a light cover: **PASS**
- [x] The tab bar hides while the keyboard is open, and comes back after: **PASS**
- [x] The tab bar never covers the reactions, even under a very long note: **PASS**
- [x] Cancelling Spotify sign-in shows no error: **PASS**
- [x] Settings says to go back and open the page again, and that works: **PASS**
- [x] Search with no internet says there is no connection: **PASS** (faked failure)
- [x] Empty Diary shows the sleeping eye. It breathes, and stays still with Reduce Motion: **PASS**
- [x] The opening is a clean pink line while the label is thin: **PASS**
- [x] Friends: the last person scrolls clear of the tab bar: **PASS**
- [x] Friends: the page scrolls when your finger starts on a friend's row, and swipe to remove still works: **PASS**
- [x] "Couldn't load your account" says to close and reopen the app, and that works. Pulling never did: **PASS**

## Fixed after the first run on a real iPhone
Checked on screen in the practice copy. Still to check on the iPhone.
- [x] React opens one row of emojis just above the button, and the song title stays clear.
      Tried with a short note, a long note and no note: **PASS**
- [x] Tap an emoji to react, tap another to switch, tap yours to remove it. A pink dot marks yours: **PASS**
- [x] Tapping the cover, the tab bar or React again closes the row: **PASS**
- [x] Each emoji is 48 points wide and high, and keeps its name for VoiceOver: **PASS** for the size and the names.
      Not tried with VoiceOver switched on
- [x] Diary: the last month scrolls clear of the tab bar, as a calendar and as a list: **PASS**
- [x] Search, the Post page and Settings had the same problem. The last thing on each now scrolls clear: **PASS**.
      Checked with extra large text, so the pages were long enough to scroll
- [x] "1 of 1" is hidden when there is only one song: **PASS**
