# How it works

## The rules everything follows

1. **One check.** Whether an action can start is decided in `Rules/Gate.luau`. The client and the server run the same code, so they agree.
2. **One file per move.** The game never waits for animation events, because the server needs the times too. The clips carry `Swing` and `Hit` events, and a test checks that they match the move file.
3. **Every action has a number.** The client starts action 12 at once and tells the server. If the server refuses it, everything tagged 12 is undone together.
4. **One hit per exchange.** The earlier contact wins. Two players never hit each other with the same exchange.
5. **One push per body.** Dashes, knockback and vaults all go through `Motion/Mover.luau`. A new push replaces the old one.
6. **Views never decide anything.** Sounds, effects and camera shake only react to what the combat code reports.

## One hit, start to finish

1. **Click.** `Controls` tells the `Combatant`, and the `Attacker` checks the gate. The swing starts on the same frame. The server gets an `Act` with the start time.
2. **Contact.** At the move's `At` time, the attacker's client checks the hit box against where it sees everyone. It shows the hit effect, sound, shake and flinch right away, and sends a `Claim`.
3. **Judging.** The server's `Judge` checks the claim. It waits up to 0.15 s if the target's own messages are still on their way, so a block that was raised in time counts.
4. **Result.** The attacker gets `Landed`. If the server disagrees with what was shown, the flinch is undone. The victim gets `Struck`, and its own client plays the reaction, the knockback and the ragdoll. Everyone else gets `Show`. A hit player's joints go loose on other screens one ping later (0.2 s at most), so the body goes limp as it launches instead of sagging first. The `Ragdolled` state still starts at once.

   On a hit that ragdolls, the attacker does not wait to see it. `View/Launch.luau` hides the victim on the attacker's screen and runs a real ragdoll of it right there, with the same joints and `Push`. The copy has a `Humanoid` in the `Physics` state, like the real body, so both fly and land the same way. Roblox can also skip physics steps for loose bodies when a PC is overloaded, but not for ones with a `Humanoid`. The copy follows where the real body slides, and goes over to it once both lie still. It stays on screen until the player has stood up, because the real body of another player moves in small hops then. If the server rejects the hit, it blends back to the real body. While they are down, the attacker's hit boxes, lock-on and hit effects use the body on screen, and the server checks that spot against its own record. If the victim evaded before the hit, the evade wins. Tune it under `Launch` in `Config/View.luau`. Each copied part is matched to its original by a temporary mark, never by its place in the list, because real players' characters can hold things that do not copy.

   Limp bodies use the `Physics` humanoid state. The `Ragdoll` state ends by itself after 1 s and throws the body back on its feet.

## Trades

Two players swing at each other. The hit that connects first wins, and the other one never counts (rule 4). At high ping the loser's own hit can reach its contact time before the news arrives, so it used to show an effect, a sound and a damage number for a hit that did not count.

- When a swing starts, the server sends `Swing` (who, which move, when) to every player within `Attack.WarnRange` studs.
- `Combat/Threats` keeps those swings for a moment. At your own contact time it checks if one of them connects first and reaches you. It uses the same order as the `Judge` (`Rules/Exchange`), and it allows for how late you see each other.
- If you are losing, the strike is marked `IsHeld`. Its effect, sound, number, flinch, shake and launch wait for the server's answer. If the hit counts after all, they play then.
- Every other hit still shows right away. A swing that misses you, is turned away, or was already stopped by a hit is not a threat.

This only changes what you see. Who wins is still decided by the `Judge` alone. Past about 300 ms of ping the news can be later than your own hit, so a false hit can still show.

| Shown right away | Waits for the server |
|---|---|
| Swing, dash, block pose | Damage |
| Hit effect, sound, shake, damage number | Knockback |
| The victim's flinch, and a launch on hits that ragdoll | Stun and ragdoll |

## Lag

- Actions are judged by when they happened, not by when the message arrived.
- A held M1 keeps its rhythm on any frame rate. A swing can be dated back by at most 0.034 s to make up for a late frame.
- Hits older than 0.35 s are thrown out, and the attacker is told.
- A hit that is already settled is never taken back.
- Other players are always seen slightly in the past. At high ping you can still be hit just after you dodged on your own screen.

## What the server checks

| Check | Limit |
|---|---|
| The action was allowed at that time | Same gate as the client, 0.05 s of slack |
| The combo step is the next one | Otherwise the combo restarts at 1 |
| The claim's time fits the move | Up to 0.35 s old |
| The attacker was where they said | 8 studs, 26 during a dash |
| The target was where the attacker saw it | 3 studs, within the last 0.35 s |
| The target was there, while ragdolled | 5 studs, plus up to 6 for the target's own lag |
| The target is inside the hit box | Same test as the client |
| Messages per player | 60 a second |

It does not check movement speed or teleports. That still has to be written before release.

## Statuses

A status is a named span of time on a fighter, such as `Stunned` from 12.1 to 12.9. Past ones are kept for 2 s, so the server can ask what was true when a late message was sent.

| Status | Effect |
|---|---|
| `Stunned` | Very slow, no actions |
| `Ragdolled` | Limp, only an evasive works |
| `Endlag` | No walking, M1, block, skill or jump. Dashes work |
| `Stumble` | After a missed or blocked front dash: slow, no dash, block or jump |
| `Blocking` | Slow, no M1, skill or jump |
| `Immune` | Hits pass through |
| `Dashing`, `SideDashCooldown`, `FrontDashCooldown`, `EvasiveCooldown`, `BlockCooldown` | Stop the matching actions |

Client code can also set these on its own fighter: `Rooted`, `NoTurn`, `ForceTurn`, `NoSprint`, `NoJump`, `NoSideDash`, `WalkSpeedOverride`, `WalkSpeedBonus`.

`Blocking`, `Ragdolled` and `Immune` are also attributes on the character, so other clients can guess the result of a hit.

## Who is who

| Module | Job |
|---|---|
| `Combat/Fighter` | The state of one fighter: kit, statuses, current swing, combo step |
| `Combat/Combatant` | One fighter that can act. Joins the `Attacker`, `Guard` and `Dasher` |
| `Combat/Referee` | Accepts or refuses every action on the server |
| `Combat/Judge` | Decides every hit, in the order they happened |
| `Combat/Threats` | Knows which swings are about to hit you, so a lost trade shows no false hit |
| `Combat/History` | Where every fighter was over the last 1.2 s |
| `Motion/Lunge` | Plays the front dash clips, slows it in front of a target, and times its strike |
| `Motion/AirMotion` | Hangs you in the air for a downslam's wind-up, then drops you |
| `client/View/Slams` | Bursts a slam's effect on the ground, on your screen and on everyone else's |
| `Motion/Body` | Joins a character to its `Combatant`, so swings, blocks, dashes and hits move it |
| `client/Session` | Builds all of the above for your character, once per spawn |
| `server/Arena` | Runs the `Referee` over everyone in the `Roster` |
| `server/Weapons` | Joins a character's weapon to its arm on spawn |
| `server/Npc/Dummies` | Turns the models in `Workspace.Dummies` into training dummies |
| `server/Npc/Npc` | A player with zero ping. It uses the same `Combatant` and the same messages |

## Check these first in Play

None of this has been run in Play yet. These parts could not be tested in Edit mode:

- Real key presses and the feel of the dashes
- Knockback and ragdolls with physics on
- The flinch you see early handing over to the real one when it arrives
- Group-owned animations and sounds
- Dying and respawning
- Two real clients on a real connection
