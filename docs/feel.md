# Feel numbers

**SB** means matched to Strikeborn's feel. **GL** means tuned earlier in Grand Line or Godfall. **Ours** means a starting guess that needs a playtest.

## M1s

Seconds from the start of the swing.

| | Hit 1 | Hit 2 | Hit 3 | Hit 4 | Source |
|---|---|---|---|---|---|
| Shared: contact | 0.233 | 0.2 | 0.278 | 0.356 | GL |
| Shared: next swing | 0.36 | 0.34 | 0.39 | | GL |
| Ulquiorra: contact | 0.317 | 0.283 | 0.283 | 0.3 | His clips, retimed |
| Ulquiorra: next swing | 0.467 | 0.517 | 0.467 | | Reference video's rhythm, about 7% slower, with a quicker hit 3 |

- Hits 1 to 3 stun for 0.8 s and do 2 damage. Hit 4 ragdolls for 2 s and does 4.
- Ulquiorra's gaps between hits are 0.433, 0.517 and 0.483 s. The first is the quickest.
- Ulquiorra's hits land at 0.28 to 0.32 s. The usual limit is 0.28, but that is when the sword arrives. He asked for slower, smoother M1s, and 15% slower was too slow.
- All four clips are retimed copies of his originals with the same poses. Each wind-up starts from still and builds up, the slash is spread over about 10 frames, and the follow-through keeps slowing down until the next swing instead of stopping. The originals are 118195595219296, 128338005066493, 105500576847683 and 94794537919629.
- `Blend` in a move file is how long the last clip fades into it. `Bridge` replaces that fade: the clip starts at once, and the leftover difference from the old pose eases out. It also keeps the speed the body and sword already had, so nothing stops for a frame when the next swing starts. The left arm is worked out from the sword arm so both hands stay together. Ulquiorra blends into hit 1 over 0.13 s, and bridges into hits 2 to 4 over 0.22, 0.2 and 0.24 s. A plain fade into hit 3 flips the sword from 0.075 s, and fades into 2 and 4 jump when a frame is late. The code is `src/client/View/Bridge.luau`; it only changes how the character looks on each screen.
- The M1 clips have no leg keys, so the walk or run keeps playing on the legs during a swing. The legs still turn with the torso. New M1 clips need their leg keys removed too, and `Bridge` leaves the hips alone.
- Ulquiorra's uptilt lands at 0.383 s, when his blade arrives; the shared one is 0.3. His downslam lands at 0.2 s (shared: 0.25), with a shorter wind-up. Both bridge out of hit 3, over 0.2 and 0.12 s. The uptilt's wind-up is eased; the strike is his timing.
- He tried a downslam that hangs in the air and drops with the strike, and had it reverted because it felt weird. Your jump carries on as normal during it.
- Every downslam bursts on the floor at the moment of the hit: right under whoever it hits, or 2.4 studs in front of you, where the blade comes down, if it misses (`Ground` in the move file). There is no burst if you are hit out of it.
- Block and the block reacts have no leg keys, so walking shows. The uptilt, downslam and hit react 3 keep his leg poses.
- The combo resets after 1.3 s. That is ours: Grand Line uses 1.1 and the other games 1.25 to 1.35.
- Missing hit 4 locks you for 0.7 s. A miss with the uptilt or the downslam locks you for 0.65 s.
- A blocked hit 1, 2 or 3 delays the next swing by 0.04 to 0.07 s past the beat. The shared endlag is 0.18 s; Ulquiorra's is 0.213, 0.297 and 0.223 s to match his beats. A blocked hit 4 costs 0.55 s.
- M1s and dashes pressed up to 0.22 s early still come out.

## Dashes

| | Speed (studs/s) | Time | Cooldown | Immune | Source |
|---|---|---|---|---|---|
| Side | 185 down to 18.5, about 29 studs | 0.475 s | 2 s | | SB |
| Front | 165, keeps 95% per frame, about 22 at the end, about 46 studs | 0.653 s | 6 s | 0.325 s | GL |
| Back | 160, keeps 91% per frame, down to 10, about 27 studs | 0.49 s | 2 s, shared with side | 0.6 s | GL |
| Evasive | Same as the dash you picked | 0.475 s | 30 s | 0.8 s | GL |

- Side and back dashes follow the camera and turn the body to face it for 0.5 s.
- A diagonal counts as a side dash. No input counts as forward.
- Attacking never changes dash speed. An M1 during a side dash fades in on top of the dash clip and fully covers it, so the swing looks the same as standing still by the time it lands. A side dash during an M1 lets that swing finish (0.18 s after its hit) and then fades into the dash.
- You can't steer a front dash with WASD. It goes where you were walking when you pressed it, and your body can't turn until it ends. In shift lock or lock-on it follows the camera.
- Dashing bodies pass through other fighters, so a dash never bumps into anyone. Walls and floors still stop it.
- The front dash strike can land from 0.325 to 0.588 s. If the target was within 17.5 studs when you dashed, they tumble and are stunned for 1.42 s.
- The front dash has three clips: a startup (0.25 s), a loop, and a strike whose blade arrives at 0.083 s. The strike starts just before the hit is expected, so the blade is in front one frame before contact. If nobody is there it swings at the end of the window, so a miss always looks like a miss.
- The front dash slows down for a target right in front of it and stops about 2.5 studs short, so close dashes do not run past them before the hit opens at 0.325 s (`Approach` in `Config/Dash.luau`). It never steers, and it ignores anyone the dash could not hit.
- Jump cancels a front dash.
- A back dash and a front dash have to wait for the M1's contact. A side dash does not.

## Block and getting up

| | Value | Source |
|---|---|---|
| Blocks hits from | The front 180° | GL |
| Goes through block | The downslam | Ours |
| Wait before blocking again | 0.15 s | GL |
| Walk speed while blocking | 4 | GL |
| Immune after a ragdoll | 0.7 s | GL |
| Longest a juggle can keep someone down | 4 s | Ours |

## Movement

| | Value | Source |
|---|---|---|
| Walk / run | 14 / 23.25 | SB |
| Running | Automatic when moving toward where the camera faces | SB |
| Backpedal | 1.5 slower | SB |
| Body lean | 0.005 rad per stud/s sideways, up to 0.2 | SB, the limit is ours |
| Jump height | 7.2, minus 0.72 for each jump within 0.75 s of the last | SB |
| Jump lock | 2 s once the height drops below 2.5 | SB |
| Jump speed cap | For 0.12 s after take-off, more than 1.2 times the jump's own speed is cut back to it. Roblox now and then applies a jump twice, which is 4 times the height | Ours |

## Parkour

| | Value | Source |
|---|---|---|
| Low vault | 17 forward and 15 up, then 25 and 5, 0.155 s each | SB |
| Medium vault | 16 forward and 18 up for 0.32 s | SB |
| Wall jump | 0.175 s cling, then 40 away, 35 forward, 25 up | SB |
| Wall jumps per airtime | 3, or 1 below about 38% health | SB |

## Lock-on (controller)

| | Value | Source |
|---|---|---|
| Range / cone | 70 studs, 60° | SB |
| Breaks at | 85 studs | SB |
| No correction within | 7° | SB |
| Turn speed limit | 150°/s sideways, 50°/s up and down | SB |

## Head camera

The camera follows the character's head, so it moves with every swing, dash and knockback. The numbers are under `HeadCamera` in `Config/View.luau`, the code is `src/client/View/HeadCamera.luau`.

| | Value | What it does |
|---|---|---|
| `Speed` | 5 | How fast the camera catches up. It starts and stops softly, and is halfway there after about a third of a second |
| `Follow` | 1 | 0 = a normal Roblox camera, 1 = follows the head all the way |
| `Height` | 0.25 | Studs above the middle of the head |

- During the M1 string the camera moves up to 1 stud, on side dashes 1.3. Idle and running barely move it.
- The first version copied the pace of The Strongest Battlegrounds (a plain ease at 7). He found it shook too much: it chased every swing. This one glides, with a third of the top speed.
- It eases in world directions, so turning around during a swing does not swing the camera around with the body.
- Roblox reads `CameraOffset` along the camera in shift lock and along the character otherwise. `CameraRules.toCameraOffset` handles both.
- First person with shift lock ignores the offset. That is Roblox's own rule.

## Camera shake

Shake only moves the camera. It never rolls it. `ShakeAmount` in `Config/View.luau` scales every shake at once: 0 is off, 1 is the full strength written in the move files. It is 0: he asked for no hit shake, so the camera only follows the head.
