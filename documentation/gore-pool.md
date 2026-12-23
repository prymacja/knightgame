# Enemy death: ground-fragment spread

Enemy death still uses the existing sampled creature pigments, native chunk dimensions, species-scaled counts, blood pool, red spray, and loot. No living/fallen actor is retained. The change concerns the horizontal motion of the textured chunks only.

`Paving.spill` returns the **actual** randomly selected wash center and radius after drawing the unchanged blood marks. Each chunk chooses a destination within 16–88% of that radius, using the same projected ellipse (0.58 horizontal-to-vertical compression) as the ground wash. Gravity, upward lift and bounce remain unchanged. The horizontal velocity solves for the planned travel, allowing the initial ballistic flight and damped subsequent hops; collisions can only shorten or redirect the movement. This preserves a brief explosion and bounce but leaves the fragments visibly grouped around the pool, rather than distributed through the room.

Run the existing live regression (from the repository root):

```text
Godot_v4.8-stable_win64.exe --headless --path abbey4 --script res://tools/enemy_gore_test.gd
```

This tests real death hooks, existing loot behavior, sampled opaque source pigments from five species, original native fragment sizes, persistence, duplicate death handling, and all eight strike headings for each species. It measures the furthest position throughout the motion as well as the final landing position in units of the actual pool radius. In one run all 322 checks passed; maximum normalized landing distances were 0.821 (small demon), 0.835 (penitent), 0.838 (cantor), 0.851 (dragon), and 0.844 (drake), all inside the main wash radius.

For actual rendered airborne and settled reference frames, run the same script without `--headless` and add `-- --preview`. It saves both frames for each species in the system temporary directory under `knightgame-enemy-gore`.