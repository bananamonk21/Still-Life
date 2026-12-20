# Round analytics

The Roblox server makes one HTTP request per completed round. The [Edge Function](functions/log-round/index.ts) validates the shared secret, checks field types and accepts only the expected game values. PostgreSQL uses `event_id` as the primary key. When a temporary error triggers a retry, the server reuses that ID to prevent double counting.

| Field | Example | Meaning |
| --- | --- | --- |
| `result` | `Caught` | How the round ended |
| `scanned` | `1` | Number of completed scans |
| `seconds` | `18.4` | Time from the first valid scan input to the round ending |
| `mode` | `Normal_one_solo_213` | Difficulty, statue count, player count and target order |
| `source` | `studio` | Studio playtest or published server |

The request omits names, user IDs and chat. The server records personal bests separately in Roblox. The analytics table cannot measure unique players. Quitting midway creates no completed round. Failed requests can be lost after three attempts.

## Configure a separate project

1. Run [schema.sql](schema.sql) once in a Supabase project with the Data API enabled. It creates the table, enables row-level security and revokes anonymous and authenticated client access.
2. Generate a private 32-byte random value encoded as 64 lowercase hexadecimal characters. Store it as `STILL_LIFE_KEY` in Supabase Edge Function Secrets and the Roblox experience's secret store. Limit the Roblox secret to your project hostname. For local playtests, configure Studio Local Secrets separately.
3. Deploy [log-round](functions/log-round/index.ts). The server uses the custom `x-still-life-key` header, so disable the platform JWT check for this function only after installing the header validation. Check that a POST without the key receives HTTP 401. Supabase administrative credentials stay inside the Edge Function.
4. In your own Studio copy, set the endpoint in [Director](../src/ServerScriptService/Director.server.luau), allow HTTP requests and enable `Telemetry` in [Rules](../src/ReplicatedStorage/Rules.luau). Keep the shared key in the secret store. The source repository uses a placeholder endpoint.
5. Complete a test round. Query the table for `source = 'studio'`. A successful request creates one row. Verify a published round separately using `source = 'live'`.

## Interpret results

[escape-rates.sql](escape-rates.sql) compares escape rates and successful escape times by mode across completed live rounds. To include only Studio playtests, change the source filter to `studio`.

The suffix `213` means the second painting was scanned first. A `123` run could have used the fixed order or drawn that sequence at random. A comparison of the two routes cannot tell you the effect of enabling the randomization switch itself.
