# BG game

The combat code for a battlegrounds game on Roblox (R6). It has four-hit M1 strings with an uptilt and a downslam, blocking, side, back and front dashes, evasives, ragdolls, vaults, wall jumps, lock-on and training dummies.

Players move their own characters, so swings and dashes start instantly at any ping. The server decides every hit.

**Status:** all the code checks pass, including fake fights at up to 250 ms ping. The client and server code has also run together on two rigs in Studio's Edit mode. Nobody has playtested it yet.

## Set it up

1. Set the avatar type to R6 in the game settings.
2. The animations and sounds only play in places owned by the group that owns them. For another place, upload your own copies and swap the ids in `Config/Animations.luau` and `Config/Sounds.luau`. The current sounds still belong to older groups, so they are silent everywhere else.
3. Get the code in. With Rojo, serve `default.project.json`. Without Rojo, copy the folders:

| Folder | Goes to |
|---|---|
| `src/shared` | `ReplicatedStorage.Framework` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `tests` | `ServerStorage.Tests` |

4. Add the effects. They are made with [Part-Icles](#credits) and played through its emit module, which should be at `ReplicatedStorage.Part_Icles`. Put each effect in `ReplicatedStorage.Assets.Effects` with one of these names: `Hit`, `Uptilt`, `Downslam`, `DashHit`, `Block`, `Evasive`. Each one has to be a part, model or attachment, not a folder. The game puts the effect's pivot at the hit. For `Block` that is the blocker's blade, and for `Downslam` it is the ground, so keep that pivot at floor level.

Missing effects are skipped, and Studio prints a warning once for each.

5. Add the weapons and dummies. They live in the place, not in this repo. [Common jobs](#common-jobs) explains both.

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

**Add a character.** Make a folder in `Moves` with a `Kit.luau` and a file for each move you want to change. Then add their ids to `Config/Animations.luau` and `Config/Sounds.luau`. Anything you leave out uses the shared version. A clip that has no id yet is skipped.

**Add an animation.** Put a `Swing` event where the weapon starts to strike and a `Hit` event where it reaches the target. Give the move file the same times: `At` is the `Hit` event, and `Whoosh.Lead` is the gap between the two. The game runs on the move file, and the `Clips` test fails if the two disagree.

**Give a character a weapon.** Put a model in `ReplicatedStorage.Assets.Weapons` with a `Handle` as its PrimaryPart and a `Motor6D` whose `Part1` is that handle. Copy the joint from the animation rig. Then name the model and the limb in `Kit.luau`: `Weapon = { Model = "Kokuyokuto", Limb = "Right Arm" }`. It is attached on every spawn.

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

`Opens` is how long after the start each action is allowed again. A typo or a missing value stops the game at startup with the exact name, such as `Ulquiorra.Basic2.Hits[1].Damge is not a known setting`.

**Try another character.** Set the `Kit` attribute on the player to the character's folder name and respawn. Ulquiorra is the only one so far.

**Change the dummies.** Every R6 model in `Workspace.Dummies` becomes a dummy where it stands. Set its `Brain` attribute to `Idle`, `Block` or `Attack`. Without one it stands still. `Attack` loops M1s all the time and only hits players. Dummies never turn to face anyone, and go back to their spot 2 s after a fight. Only `Attack` and `Block` hold a sword; `ArmedBrains` in `Config/Dummies.luau` decides that. A `Kit` attribute picks its character. If its whole look is one mesh, name that mesh `Body` and weld it to the torso: it then ragdolls as one solid piece instead of loose limbs. It respawns 3 s after dying.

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

Hold jump on the fourth M1 for an uptilt. Do the fourth M1 in the air for a downslam, which goes through block. Dash sideways or back while ragdolled to evade.

Moves miss ragdolled players unless the hit has `HitsRagdolled = true`. Such a hit pushes them again. With a `Ragdoll` time it also keeps them down longer, up to `Ragdoll.MaxTime` in `Config/Combat.luau`. It never stuns them, so they can still evade.

The combat report shows extra waits before swings, time between swings, server reply times, refused actions, hits the server changed and hits held back in trades. Print it after something feels off.

## Tests

Run this in Studio's command bar. It takes a few seconds and does not start the game:

```lua
require(game.ServerStorage.Tests:Clone())()
```

`Spec` checks the rules and compares each character's M1 numbers with the feel targets. `Fights` runs two to four simulated players through strings, trades, blocks, dashes, evasives, lag spikes and cheating attempts. `Clips` loads every animation and compares its events with the move files. `Motion` checks where downslams land and how front dashes end at different ranges and pings.

## Not included yet

Skills, awakening, HUD, character select, saving, mobile buttons, and speed or teleport checks.

## Credits

- [ByteNet](https://github.com/ffrostfall/ByteNet) by ffrostfall and [GoodSignal](https://github.com/stravant/goodsignal) by stravant, both MIT. See [THIRD_PARTY.md](THIRD_PARTY.md).
- Effects use Qwinkle's Part-Icles. Its source may not be uploaded to a repo, so it is not here. A game that makes money has to credit "Qwinkle's Part-Icles".
