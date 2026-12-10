# MAD WORLD Frontend Preview

Responsive Korean/English frontend for MAD WORLD. Includes five Supabase-backed worlds, anonymous player sessions, realtime lobby rosters, private role draws, and stored votes.

## Included screens

- Landing page and optional nickname input
- Five world/server selection
- Recruitment lobby with illustrative player roster
- Secret role card reveal
- Game dashboard with sample law voting, happiness meter, market chart, stock trading, and player assets
- Mock results and leaderboard

## Run locally

From this directory:

```sh
python3 -m http.server 4173
```

Open `http://localhost:4173` in a browser.

The Vercel deployment reads SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in its /api/config function. The browser uses anonymous Supabase Auth; secret roles are assigned by a database RPC and stored under row-level security. Do not put a service-role key in browser code.

The current prototype persists room membership, role draws, and votes. Stock prices and trades remain demo data.
