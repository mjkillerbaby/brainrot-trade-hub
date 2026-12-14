# Brainrot Trade Hub

Static site hosted on GitHub Pages. Trade and giveaway posts are browser-local; community chat uses Supabase Auth, Postgres, and Realtime.

## Connect shared chat

1. Create a Supabase project.
2. In **SQL Editor**, run [`supabase/setup.sql`](supabase/setup.sql).
3. In `index.html`, replace `YOUR_SUPABASE_PROJECT_URL` and `YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY` with the project's API URL and publishable (or legacy anon) key. These browser credentials are public; **never** put a service-role key in the site.
4. In Supabase **Authentication → URL Configuration**, set the Site URL to `https://mjkillerbaby.github.io/brainrot-trade-hub/` and add it to the Redirect URLs.
5. In **Authentication → SMTP Settings**, configure a verified SMTP sender if confirmation messages are not delivered. The site's resend button can request another message, but delivery depends on the Supabase project's email configuration.
6. Commit and push the change to `main`; GitHub Pages deploys it automatically. Create your account from the site's **Community** page. If email confirmation is on, confirm your email and sign in.
7. In Supabase **Authentication → Users**, copy your account's UUID. In **SQL Editor**, assign the owner account, replacing the UUID below:

   ```sql
   update public.site_settings
   set owner_id = 'YOUR_AUTH_USER_UUID'
   where singleton = true;

   update public.profiles
   set display_name = 'Owner'
   where id = 'YOUR_AUTH_USER_UUID';
   ```

The database checks the signed-in account before accepting the reserved `Owner` name. Chat messages use the authenticated user's ID and the profile name stored in the database; changing browser storage or submitting a forged name does not grant owner status. Keep account credentials private and enable email confirmation to reduce fake accounts.

The project is not connected until the Supabase URL and public key have been configured and the owner account has been assigned. No service-role key or user password is needed in this repository.
