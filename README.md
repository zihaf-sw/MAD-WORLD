# MAD WORLD

A Korean/English multiplayer game MVP deployed on Vercel with Supabase Auth, Postgres RPCs, and Realtime. WORLD 01 (GENESIS) is the active server.

## Play flow

- Join with an optional nickname using an anonymous Supabase Auth session.
- See the real lobby roster and server count; a 30-second recruitment countdown starts with the first player.
- Reveal a per-player secret role. The role is stored server-side and is restored on reconnect.
- Play a five-minute match with 46 bills. Vote windows, round settlement, happiness, stock prices, and cash/share trading are validated by Postgres functions.
- Reconnect to the same lobby and see the server's elapsed time and game state.

The frontend is responsive and supports Korean and English. Card art is stored as separate PNG files in `public/cards/`.

## Run locally

From this directory:

```sh
python3 -m http.server 4173
```

Open `http://localhost:4173`.

Vercel's `/api/config` function reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. Enable Anonymous Sign-Ins in Supabase Auth settings for guest play. Never put a service-role key in browser code.

## Database

Apply the SQL migrations in `supabase/migrations/`. Game data uses the `mad_world_*` tables and server-side RPCs. Secret roles are readable only by their owner; balances and holdings are server-validated. The user interface currently exposes WORLD 01 only. The first human starts a 30-second countdown. When it ends, server-controlled bots fill the lobby to 15 if needed and cast one rule-based vote per round. A full lobby starts immediately. Bots are labeled in the roster and results. The home and world selection screens show the shared recruitment clock. Refreshing a completed match restores its results, and replay enters the next available match.

This is an MVP. Only the implemented single-world match loop is live; role abilities, full role-specific victory adjudication, persistent historical records, and 250-player load testing are not complete.
