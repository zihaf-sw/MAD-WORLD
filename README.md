# MAD WORLD

A Korean/English multiplayer game MVP deployed on Vercel with Supabase Auth, Postgres RPCs, and Realtime. WORLD 01 (GENESIS) is the active server.

## Play flow

- Join with an optional nickname using an anonymous Supabase Auth session.
- See the real lobby roster and server count. A 30-second recruitment countdown starts with the first player and stays visible while viewing the role card.
- Reveal a per-player secret role. The role is stored server-side and is restored on reconnect.
- Play a ten-minute match with 46 bills. New matches start with 30 seconds to trade before the first bill. Each bill has a 10-second ballot and a 2-second settlement period. Vote windows, round settlement, happiness, stock prices, and cash/share trading are validated by Postgres functions.
- Reconnect to the same lobby and see the server's elapsed time and game state.

The frontend is responsive and supports Korean and English. Card art is stored as individual WebP files with PNG fallbacks in `public/cards/`. The landing page features the General Investor.

## Run locally

Set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in `.env.local` using a development Supabase project. Enable Anonymous Sign-Ins in that project's Auth settings. Use the publishable key for browser access.

```sh
npx vercel dev --listen 4173
```

Open `http://localhost:4173`. The Vercel development server serves both the page and the `/api/config` function required to join a match.

## Database

For a new game database, apply the SQL migrations in `supabase/migrations/` in timestamp order. The main deployment uses a shared project with other apps; apply only the pending MAD WORLD migration there. Game data uses the `mad_world_*` tables and server-side RPCs. Secret roles are readable only by their owner; balances and holdings are server-validated. The user interface currently exposes WORLD 01 only. The first human starts a 30-second countdown. When it ends, server-controlled bots fill the lobby to 15 if needed and cast one rule-based vote per round. A full lobby starts immediately. At the end of a ballot, each eligible human without a vote gets one random vote. The server accepts at most one choice per player per ballot. Bots are labeled in the roster and results. The home and world selection screens show the shared recruitment clock. Refreshing a completed match restores its results, and replay enters the next available match.

This is an MVP. Only the implemented single-world match loop is live; role abilities, full role-specific victory adjudication, persistent historical records, and 250-player load testing are not complete.
