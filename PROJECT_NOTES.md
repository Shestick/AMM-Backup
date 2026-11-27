# Third Axis — project notes for the agent

Summary of design and technical decisions agreed so far. Read before working on the code.

## Context
- Module: CT005-3-3 Advanced Multimedia (APU), individual assignment, due Week 14. The proposal is in this directory.
- Tools: Adobe Animate, ActionScript 3, published for **AIR desktop**. OOP architecture.
- Base: the previous project (a lane runner with octahedra flying toward the player) on the user's own 3D engine: `Vec3`, `Quaternion`, `ProjectUtils.toScreen`, `Octahedron`, `DifficultyManager`, `Main`, `Hero`, `GameSettings`.
- New game: a simplified Ultrakill-style first-person shooter.
  - Scope: Tutorial → Arena 1 → Arena 2 (movement on 2 axes) → Wings (unlock the 3rd axis) → Arena 3 (vertical) → one bullet-hell Boss → Ending.
  - One weapon and a parry (reflects projectiles back at their source).
  - Pause menu (resume / settings / restart / quit), Settings (volume per channel, mute, sensitivity, flash reduction), result screen with statistics, rank and printing.
- Brief requirements that the game must cover:
  - Content loaded externally: levels, waves, boss patterns and text from XML/JSON at runtime.
  - Ease in/out animation.
  - Processing feature (statistics calculation) and printing (`PrintJob`).
  - Sound control: volume, mute, positional pan/volume.
  - Self-recorded voice lines.
  - 2D/3D elements.

## Engine: agreed changes
1. **Unify world units.** Currently `toScreen` scales x/y by `scaleMod` (×60) and z by `/widthMod` (÷2), and the world mixes units too (`lineWidth = 300` vs `spawnZ = 35`). With a rotating camera this breaks. Use one unit on all axes, uniform model scale, perspective only through focal length. This is the first refactoring step; the user already plans it.
2. **Remove per-frame allocations (GC load).** The main source is `toScreen` returning `new Point` on every call. Fix: `toScreen(..., out)` writes into a ready object, the same way `rotateVec3(v, out)` already does. Create the `Point`s once in the constructor. Other allocation sources:
   - `Quaternion.fromAxisAngle` every frame: normalize the rotation axis once in the constructor, and avoid a new quaternion each frame.
   - `new Event("inInteractZone")` every frame: replace with a direct collision check.
   - `clone()` / `new Vec3` in `updatePlayer`.
3. **Object pool for projectiles.** Pre-create N `Octahedron`s, use `reset(...)` instead of the constructor, and return to a free list instead of deleting. Unused objects stay off the stage and are not drawn. Fixed limit `MAX_BULLETS`. When exhausted, either skip the spawn or reuse the oldest. Rare doubling growth is an option.
4. **Flat arrays (later, together with fill).** Keep screen coordinates in a fixed `Vector.<Number>(n*2, true)` as `[x0,y0,x1,y1,…]`. This is the format for batch drawing:
   - `graphics.drawPath(commands, data)`: all edges in one call; `commands` are precomputed per mesh.
   - `graphics.drawTriangles(vertices, indices, null, TriangleCulling.…)`: all filled faces in one call.
5. Draw vertex dots in a single `beginFill` → many `drawRect` → `endFill`.
6. **No shadows** in the new game.
7. Projectiles are truncated octahedra (24 vertices / 36 edges / 14 faces), about 50 on screen. Possible savings:
   - One shared mesh with synchronous rotation: rotate once per frame, then per projectile only translate and project.
   - LOD: plain octahedron or a point at distance.
8. Sort by depth **every frame**. Speeds are randomized ±5%, so projectiles overtake each other and break the old spawn-time ordering.
9. Measure before optimizing further: `getTimer()` around transform / draw / collisions; budget is 16.6 ms per frame.

## Postponed (discuss with the user first)
- **Camera.** DONE as a proof of concept in OctaHero (free fly + mouse look); how it works is in `REFACTOR_LOG.md`, "Функция 2". Original notes:
  - View transform = inverse of the camera transform (conjugate quaternion).
  - Multiplication order: yaw in world axes (`deltaQ × orientation`), pitch in local axes (`orientation × deltaQ`).
  - Currently `orientation.multiply(deltaQ)` = `orientation × deltaQ`, a local rotation.
- **Near-plane clipping**, in camera space before projection. DONE for polygons (floor) and edges (projectiles); triangles/fill not yet. Original notes:
  - Edges: replace the point behind the camera with `A + t(B−A)`, `t = (near − zA)/(zB − zA)`.
  - Polygons: Sutherland–Hodgman against one plane; a triangle with one vertex behind becomes a quad (2 triangles).
  - Do back-face culling before clipping; compute sort depth from the clipped polygon.
  - Today `perspective = focal/(z + screenDistance)` has no guard against ≤ 0.
- **Collisions in 3D.** Not discussed in detail yet.
  - Discussed so far: sphere–sphere for projectiles and player, AABB or sphere–AABB for walls (axis-aligned walls).
  - The old `hitTestObject` used the 2D bounds of the sprite, which included the shadow.
- **Mouse lock.** `Stage.mouseLock` works only in `StageDisplayState.FULL_SCREEN_INTERACTIVE`. The user will check this.
- Filling polygons (painter's algorithm + flat shading) is a planned extension, not a commitment.

## Rejected
- Fixed simulation timestep: the user sees no need. Do not push it again.

## Small bugs in the old code
- `player.gotoAndStop(0)`: frames start at 1.

## Working with the user
- Conversation in Russian; setting and UI names in English.
- Background in physics and maths, weak at art: favour procedural and mathematical solutions.
- Wants disagreement and arguments, not agreement; dense text without filler.
- When diagnosing, start from what the user has already reproduced. If the user states something confidently, test that first.
- Give information in portions: one big topic at a time.
