# Lumen greybox (Godot 4.7)

A playable greybox of the whole Lumen loop from the concept doc: walk the valley, scan four
brass survey markers, watch the lantern grow brighter and the thorns curl away, then carry the
finished map up to the Lighthouse and light the beacon. The ground and cliffs are still simple
blocks (now with a light procedural texture: grass, cobbles, stone), dressed with twelve Tripo
models in `models/world/`: the brass survey posts, the Lighthouse, trees, ruined arches, the
charging nook Lumen wakes in, the Old Square fountain and lamplighter statue, Archive bookshelves,
thorn hedges at the gates, glowcap clusters in the caves (their teal caps light up as Lumen comes
near), ruined wall pieces in the Square and Archive, and cliff rocks along the cliff tops and as the
cave pillars. The models are only the look: the invisible blocks underneath still do the
collision, so the layout plays exactly as before. The two gateway arches over the path are at
their true shape now (9 m tall, 3 m opening) with solid pillars; the other arches block nothing. Lumen is the
v2 Tripo model (`models/lumen.glb`, taller egg body, lantern on a stalk; animations idle, walk,
look_around for scanning and wave_goodbye_01 at the beacon). The first model is kept in
`models/old-lumen-v1/` (Godot ignores that folder).

## Play it

Double-click `Play Lumen.command` (the first time, macOS may ask you to right-click it and
choose Open). Or open `project.godot` in Godot and press F5.

| Key | What it does |
| --- | --- |
| W A S D or arrow keys | Walk |
| Mouse (click the window first) or Q / E | Turn the camera. Esc frees the mouse. |
| Space | Scan a survey marker, or place the map in the beacon |
| M or Tab | Open or close the survey map |
| R | Start again |

The lantern pulses faster as you get close to a marker you haven't scanned yet. Once it is bright
enough, the firefly darts toward the next one.

## The route

1. **The Alcove**: the first marker is just outside where Lumen wakes up.
2. **The Old Square**: the marker hides behind the statue at the back.
3. **The Archive**: up the ramp to the west, through thorns that open at 2 places mapped.
4. **The Glowcap Caves**: north of the Archive, through thorns that open at 3 places mapped.
5. **The Lighthouse**: east and up from the caves, through thorns that open once the map is finished.

## Changing it

Everything is built in `main.gd`. The layout lives in the lists at the top (`FLOORS`, `RAMPS`,
`WALLS`, `MARKERS`, `GATES`), and the brightness and sky for each step are in `LIGHT_RANGE`,
`LIGHT_ENERGY` and the `SKY_*` lists. The map screen is drawn by `map_view.gd`.

## Automatic test

`Godot --headless --path lumen-greybox -- --autoplay` makes Lumen walk the whole route by itself
and prints `AUTOPLAY OK` when it reaches the ending (or `AUTOPLAY FAIL` with where it got stuck).
Add `--shots=/some/folder` (without `--headless`) to save screenshots along the way.
`-- --gallery=/some/folder` (without `--headless`) saves four posed views of the world instead
(Alcove, the charging nook, a survey post, the Old Square, a thorn gate, the Archive, the
Glowcap Caves, the Lighthouse at the ending) and prints the frame rate at each; see
`shots-world-2/`.
