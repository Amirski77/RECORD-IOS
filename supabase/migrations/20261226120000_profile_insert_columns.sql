-- Let the app fill in only the id and the username of a new profile.
--
-- The policy "Users can insert their own profile" already makes sure a person
-- can only create their own row. It says nothing about what is in the row, so
-- someone calling the API directly could start with a 999-day streak. Updates
-- were limited to safe columns in 20261118145805_server_side_streaks; this
-- does the same for inserts. Every other column has a default.
--
-- The app needs this insert for people who come in through Apple: they have no
-- username yet, so handle_new_user() makes no profile for them, and the
-- "Choose a username" page adds it. Keep that empty branch in
-- handle_new_user(): it is no longer only for old builds.

revoke insert on table public.profiles from anon, authenticated;
grant  insert (id, username) on table public.profiles to authenticated;
