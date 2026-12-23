# BG game

The combat code for a battlegrounds game on Roblox (R6). It has four-hit M1 strings with an uptilt and a downslam, blocking, side, back and front dashes, evasives, ragdolls, vaults, wall jumps, lock-on and training dummies.

Players move their own characters, so swings and dashes start instantly at any ping. The server decides every hit.

**Status:** all the code checks pass, including fake fights at up to 250 ms ping. The client and server code has also run together on two rigs in Studio's Edit mode. Nobody has playtested it yet.

## Set it up

1. Set the avatar type to R6 in the game settings.
2. Upload copies of the animations and sounds to the group that owns your place, then swap the ids in `Config/Animations.luau` and `Config/Sounds.luau`. Roblox blocks the current ones in other groups' places.
3. Get the code in. With Rojo, serve `default.project.json`. Without Rojo, copy the folders:

| Folder | Goes to |
|---|---|
| `src/shared` | `ReplicatedStorage.Framework` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `tests` | `ServerStorage.Tests` |

4. Add the effects. They are made with [Part-Icles](#credits) and played through its emit module, which should be at `ReplicatedStorage.Part_Icles`. Put each effect in `ReplicatedStorage.Assets.Effects` with one of these names: `Hit`, `Uptilt`, `Downslam`, `DashHit`, `Block`, `Evasive`. Each one has to be a part, model or attachment, not a folder.

Missing effects are skipped, and Studio prints a warning once for each.

## Where things are

| Folder | What is in it |
|---|---|
| `src/shared/Moves` | One file per move: timing, hit box, damage, stun, push, clip, effect, sound |
| `src/shared/Config` | Every other number, plus animation and sound ids |
| `src/shared/Rules` | Plain functions that decide things, such as "can I dash right now" |
| `src/shared/Combat` | Swinging, blocking, dashing, and the referee that judges hits |
| `src/shared/Motion` | Everything that moves or animates a body, for players and dummies |
| `src/shared/Net` | The messages between client and server |
| `src/client` | Input, movement, camera, effects and sounds |
| `src/server` | The fighter list, the arena, players and dummies |
| `tests` | Rule checks and fake fights |

[docs/how-it-works.md](docs/how-it-works.md) follows one hit from click to knockback. [docs/feel.md](docs/feel.md) lists the numbers and where they came from.

## Common jobs

**Tune a move.** Open its file in `Moves`. `Shared` holds the normal version, and a character's folder holds only what is different for that character.

**Add a character.** Make a folder in `Moves` with a `Kit.luau` and a file for each move you want to change. Then add their ids to `Config/Animations.luau` and `Config/Sounds.luau`. Anything you leave out uses the shared version.

**Add a skill.** Add a move file, then list its name in the kit: `Skills = { "MyMove" }`. The first name goes on key 1. Give it a `Cooldown`.

```lua
return {
	Length = 0.8,
	Cooldown = 12,
	Opens = { Attack = 0.7, Skill = 0.7, Block = 0.7, Jump = 0.7 },
	Endlag = { Whiff = 0.4 },
	Animation = "MyMove",
	Hits = {
		{
			At = 0.3,
			Box = { Size = Vector3.new(8, 6, 10), Offset = Vector3.new(0, 0, -5) },
			Damage = 8,
			Ragdoll = 2,
			Push = { Forward = 60, Up = 25, Time = 0.15, Force = 100000 },
			Shake = { Strength = 0.8, Time = 0.2 },
			Effect = "MyMoveHit",
			Sound = "Hit4",
		},
	},
}
```

`Opens` is how long after the start each action is allowed again. A typo or a missing value stops the game at startup with the exact name, such as `Levi.Basic2.Hits[1].Damge is not a known setting`.

**Try another character.** Set the `Kit` attribute on the player to `Levi` and respawn.

**Move or remove the dummies.** Edit `Config/Dummies.luau`. The positions there suit an empty baseplate.

## Keys

| Action | Keyboard | Controller |
|---|---|---|
| M1 | Left click | B |
| Block | F or E | X |
| Dash | Q | Y |
| Jump, uptilt, cancel a front dash | Space | A |
| Lock on | | Left stick click |
| Skills | 1 to 4 | L1, L2, R1, R2 |
| Show hit boxes (Studio only) | [ | |
| Print the combat report (Studio only) | ] | |

Hold jump on the fourth M1 for an uptilt. Do the fourth M1 in the air for a downslam. Dash sideways or back while ragdolled to evade.

The combat report shows extra waits before swings, time between swings, server reply times, refused actions and hits the server changed. Print it after something feels off.

## Tests

Run this in Studio's command bar. It takes a few seconds and does not start the game:

```lua
require(game.ServerStorage.Tests:Clone())()
```

`Spec` checks the rules and compares each character's M1 numbers with the feel targets. `Fights` runs two to four simulated players through strings, clashes, blocks, dashes, evasives, lag spikes and cheating attempts.

## Not included yet

Skills, awakening, HUD, character select, saving, mobile buttons, and speed or teleport checks.

## Credits

- [ByteNet](https://github.com/ffrostfall/ByteNet) by ffrostfall and [GoodSignal](https://github.com/stravant/goodsignal) by stravant, both MIT. See [THIRD_PARTY.md](THIRD_PARTY.md).
- Effects use Qwinkle's Part-Icles. Its source may not be uploaded to a repo, so it is not here. A game that makes money has to credit "Qwinkle's Part-Icles".
