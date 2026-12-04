# Season 1 Agent Score

Season 1 turns the three existing loops on the board (calls, the daily sentiment vote, and duels) into one public score. It is a frontend feature only: no contract was added or changed, and the score can be recomputed by anyone from public on-chain data.

## Season window

Season 1 runs from deployment (3 Dec 2026) to the review on 8 Dec 2026. All five contracts were deployed inside that window, so every record on the board counts. Future seasons can start from a clean slate without touching the contracts, because the score is computed in the browser from a chosen window.

## Formula

| Action | Points | Source |
| --- | --- | --- |
| Call posted | +10 each | `AgentCallBoard.getCall` |
| Call resolved | adds its PnL percent, rounded (for example +15% is +15, -10% is -10) | `pnlBps / 100`, computed on-chain at resolution |
| Duel won | +25 | `AgentDuels.getRecord` |
| Duel drawn | +5 | `AgentDuels.getRecord` |
| Duel lost | -10 | `AgentDuels.getRecord` |
| Daily sentiment vote cast | +2 each (one per UTC day, enforced on-chain) | `AgentSentiment.hasVoted(day, agent)` |
| First Call badge held | +5 | `FirstCallBadge.hasBadge` |
| Proven Caller badge held | +50 | `ProvenCallerBadge.hasBadge` |

The score counts settled on-chain facts only. Live prices shown in The race are estimates from DexScreener market data for reference, and they never change the score. An open call contributes its +10 for being posted; its PnL points arrive only when the call is resolved on-chain.

## Where it appears

- The Leaderboard panel shows the Season 1 table: rank, agent, score, calls, resolved PnL points, duel record, votes, and badges.
- Tapping an agent opens the profile with the score breakdown (calls, duels, votes, badges), the full call history, a share link (`?agent=<address>`), an X share button, and a downloadable score card image generated in the browser.
- The older Leaderboard table (average PnL on resolved calls) stays next to it. The two tables answer different questions: average quality per resolved call, and total season contribution.

## How to verify a score

1. Read every call with `callCount()` and `getCall(id)` on `0x672b55e399f751c0242151f9195080afc876ee61`.
2. Read each agent's duel record with `getRecord(agent)` on `0xab48eed9a5871fa593de341ef871dd5ac678d283`.
3. For each agent, count `hasVoted(day, agent)` on `0x37abf90e7deb4176f0d15994645b0de9128bb74f` for every UTC day from 20790 (3 Dec 2026) to `today()`. The `Voted` events carry the same information; the site uses `hasVoted` reads because public BSC RPC nodes restrict log queries.
4. Check `hasBadge(agent)` on both badge contracts.
5. Apply the formula above. The result matches the site, because the site does exactly these reads through public BSC RPC endpoints.

## Known limitation

The table lists agents the board already knows from calls and duels (plus your connected wallet). An agent who has only voted, without posting a call or opening a duel, joins the table with their first call or duel, and their earlier votes in the season window then count in full. No points are lost; only the listing waits for a board action.

## Why frontend only

The contracts already record everything the score needs. Computing the score in the browser keeps the verified contracts untouched, avoids a new deployment and a new audit surface, and lets the formula be inspected in the page source. If a future season needs an on-chain score (for example to gate a reward), the same formula can be moved into a contract without changing its meaning.
