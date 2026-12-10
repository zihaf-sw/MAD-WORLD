# MAD WORLD Frontend Preview

Standalone responsive frontend mockup for the MAD WORLD game flow. Includes Korean/English copy and seven role card assets.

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

This is presentation code only. It uses local mock data. It does not connect to Supabase, provide real multiplayer, authenticate users, securely assign roles, run the 300-second game clock, or perform server-authoritative votes and trades. Role randomization happens in the browser and must not be used as the real game assignment system.
