# MAD WORLD

A Korean/English multiplayer game MVP deployed on Vercel with Supabase Auth, Postgres RPCs, and Realtime. WORLD 01 (GENESIS) is the active server.

## Play flow

- Join with an optional nickname using an anonymous Supabase Auth session.
- See active players in the lobby and match. Idle or closed tabs stop counting when their presence expires; multiple tabs count as one player. A 30-second recruitment countdown starts with the first player and stays visible while viewing the role card.
- Reveal a per-player secret role. The role is stored server-side and is restored on reconnect.
- Play a ten-minute match with 46 bills. New matches start with 30 seconds to trade before the first bill. Each bill has a 10-second ballot and a 2-second settlement period. Vote windows, round settlement, happiness, stock prices, and cash/share trading are validated by Postgres functions.
- Reconnect to a match you joined before it started. Once a match starts, other players wait for the next lobby.

The frontend is responsive and supports Korean and English. Card art is stored as individual WebP files with PNG fallbacks in `public/cards/`. The landing page features the General Investor.

## Run locally

Set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in `.env.local` using a development Supabase project. Enable Anonymous Sign-Ins in that project's Auth settings. Use the publishable key for browser access.

```sh
npx vercel dev --listen 4173
```

Open `http://localhost:4173`. The Vercel development server serves both the page and the `/api/config` function required to join a match.

## Database

For a new game database, apply the SQL migrations in `supabase/migrations/` in timestamp order. The main deployment uses a shared project with other apps; apply only the pending MAD WORLD migration there. Game data uses the `mad_world_*` tables and server-side RPCs. Secret roles are readable only by their owner; balances and holdings are server-validated. The user interface currently exposes WORLD 01 only. The first human starts a 30-second countdown. When it ends, server-controlled bots fill the lobby to 15 if needed and cast one rule-based vote per round. A full lobby starts immediately. At the end of a ballot, each eligible human without a vote gets one random vote. Players can change their vote until the ballot closes. The server counts each player's last saved choice only. Bots are labeled in the roster and results. The home and world selection screens show the shared recruitment clock. Refreshing a completed match restores its results, and replay enters the next available match.

This is an MVP. Only the single-world match loop is live. New matches show aggregate votes during the ballot, the final vote margin, law-specific market outlooks, and each player's own portfolio impact. Bots have roles, trade with the same starting cash as humans, and vote toward their objectives. The final screen separates asset ranks from role mission results. New matches also include one-use role abilities, happiness tradeoffs and participant-only debate with labeled bot messages that explain each bot’s position. Bots may use happiness abilities late in the match when doing so can achieve their own goal. Persistent historical records and 250-player load testing are not complete.

## Music

Use the Music button to enable the soundtrack. The last 30 seconds of a match use a separate track. Both tracks are parts 1 and 2 of [Electric City by Tsorthan Grove](https://opengameart.org/content/electric-city), released under CC0.
