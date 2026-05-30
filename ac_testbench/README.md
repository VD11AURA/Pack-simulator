# ac_testbench

A **server-authoritative admin test bench** for a *private* FiveM test server.
It looks and feels like a mod menu (Lua + NUI), but it is the opposite of a
cheat: every action is **ACL-gated, validated on the server, and logged**. Use
it to verify that your anti-cheat and server-event hardening detect, reject and
record unauthorized actions.

> ⚠️ **Intended use:** your own test server, with your own admin identifiers.
> This resource is deliberately *not* an injectable client cheat and contains no
> anti-cheat evasion. A real cheat bypasses the server; this tool routes
> everything *through* the server so you can confirm your defenses work.

## What it tests

| Test            | What happens                                                                 |
|-----------------|------------------------------------------------------------------------------|
| Teleport        | Server validates coords are inside map bounds, logs, then moves the ped.     |
| NoClip sim      | Server logs the toggle; client runs a local free-cam so you can watch the AC react. |
| Vehicle spawn   | Server checks the model against an allow-list, logs, then spawns.            |
| Weapon give     | Server checks weapon allow-list + caps ammo, logs, then gives.               |
| Money event     | Server validates the amount range. Out-of-range = **failed test** (your economy/AC should reject it). |

Every request is logged with: timestamp (UTC ISO + epoch), server player id,
player name, **all identifiers**, action, parameters and result
(`ALLOWED` / `DENIED` / `INVALID`).

## Install

1. Copy the `ac_testbench` folder into your server `resources/`.
2. In `server.cfg`:

   ```cfg
   # required server lock — pick a long random secret
   set ac_testbench_key "your-long-random-secret"

   # authorize your admins (ACE)
   add_ace group.admin actestbench.use allow
   add_principal identifier.fivem:1234567 group.admin

   ensure ac_testbench
   ```

3. (Recommended) Also fill `Config.AdminIdentifiers` in `config.lua` with your
   admin license/fivem identifiers for defense-in-depth.

The resource **refuses to start** until `ac_testbench_key` is set to a private
value, so it cannot be dropped onto a foreign server and "just work".

## Use

In-game, run `/actestbench`. The client asks the **server** for permission; the
menu only opens if the server authorizes you. Closing: `ESC` or the `×` button.

## Logs

JSON-lines at `ac_testbench/logs/ac_testbench.log` (and console). Optionally set
`Config.Logging.webhook` to mirror events to Discord.

## Hardening checklist this helps you verify

- [ ] Does your AC flag abnormal client movement (NoClip sim)?
- [ ] Are money/economy events server-validated and bounded?
- [ ] Are entity/vehicle spawns allow-listed and attributed to a player?
- [ ] Are weapon grants bounded and logged?
- [ ] Are all admin actions attributable to an identifier + timestamp?
