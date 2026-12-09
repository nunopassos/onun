# Unwound asset lab: Nano Banana prompt pack

Four first assets: two characters, one vehicle, one building. Each one goes
through three rounds in Gemini (Nano Banana), then I take it from there.

1. **Explore**: one sheet of six different ideas. You pick the one you like (or mix two).
2. **Refine**: one sheet of variations on your pick. You pick the final design.
3. **Turnaround**: front, left side, back, right side on one sheet. This is what Tripo turns into 3D.

Drop every image you like into this thread (or the `asset-lab/concepts` folder) with a one-line note
like "Inspector, explore, I like #4 but with #2's hat". After round 3 I cut the sheet into
separate views, send them to Tripo, rig the characters, clean everything in Blender and put it on
a turntable in Godot.

## How to use the prompts

- Start **one Gemini chat per asset** and keep all three rounds in that chat, so it remembers the design.
- Paste the **style block** at the top of round 1. In rounds 2 and 3 the chat already has it.
- Set the aspect ratio when Gemini asks (or write it in the prompt): 3:2 for rounds 1 and 2, 16:9 or 21:9 for turnarounds.
- If a result drifts (wrong colours, extra details, text labels), say so in plain words in the same chat:
  "same design, but remove the text and make the background flat grey". Small fixes work better than re-rolling.
- In round 2 and 3, **attach the image you picked** to the message, as well as naming it.

---

## Style block (paste at the start of every round 1)

> World: "Unwound", a sun-bleached frontier railway town called Brass Junction, where every machine
> runs on wind-up clockwork and the whole town has stopped, frozen mid-moment. Look: stylised 3D
> game art, like a hand-painted animated film. Chunky, readable silhouettes, slightly exaggerated
> proportions, rounded forms, soft painterly textures with light wear and scuffs. Palette: rust red,
> verdigris teal, polished brass and gold, warm sand, cream, dark iron. Materials: riveted metal,
> worn leather, canvas, enamel paint, wood. Warm, hopeful, a little melancholy. Not photoreal, not
> anime, not grimdark.

The capital, where the antagonists come from, has its own look: **deep navy, cold white light,
smoked glass, polished steel**, clean and severe against the town's warm brass.

---

## 1. The Lamplighter Inspector (character, antagonist)

The capital's official who keeps frozen towns frozen. Commands the Lamplighter drones with a lantern staff.

**Round 1: explore**
> [style block]
> Concept exploration sheet for a character: the Lamplighter Inspector, an official sent from the
> capital to keep frozen towns frozen. Tall, severe, controlled. Carries a lantern staff that throws
> cold white light and commands patrol drones. Capital look: deep navy, cold white light, smoked
> glass goggles or lenses, polished steel, with small clockwork details. Show 6 clearly different
> full-body designs side by side in a 3x2 grid, each a different silhouette idea (long coat,
> caped, armoured, lanky, stout, etc.). Neutral standing pose, flat light grey background, a small
> number under each design. 3:2.

**Round 2: refine** (attach your pick)
> Take design #N [and the hat/coat from #M]. Show 4 variations of just that design side by side:
> vary the coat shape, the lantern staff and the face/headwear, keep everything else the same.
> Full body, neutral pose, flat light grey background, small number under each. 3:2.

**Round 3: turnaround** (attach your final pick)
> Character turnaround sheet of exactly this design, for 3D modelling. Four full-body views in one
> row, left to right: front, left side (facing left), back, right side (facing right). Same height
> and scale in every view, feet on the same line. Relaxed A-pose: arms angled about 30 degrees down
> away from the body, hands open and empty (no lantern staff), legs slightly apart, nothing
> overlapping the body.
> Orthographic camera, no perspective. Flat even lighting, no cast shadows, plain flat light grey
> background, wide empty gap between views. No text, no labels, no arrows. 21:9.

(I'll make the lantern staff as its own prop, so the character keeps clean hands for rigging.)

---

## 2. Bellwether (character, clockwork automaton)

The town's big, gentle maintenance automaton: water pumps, rail switches, heavy lifting. Frozen
mid-task when the town stopped. A non-human body, to test how Tripo handles a robot rig.

**Round 1: explore**
> [style block]
> Concept exploration sheet for a character: Bellwether, a big, gentle clockwork maintenance robot
> who keeps a frontier railway town running: pumps water, throws rail switches, carries heavy
> loads. Two arms, two legs, roughly twice the height of a person. Built from boilers, pipes, brass
> bells and enamelled panels, with a large wind-up key in its back. Friendly face made of a gauge,
> a lamp or a grille. Show 6 clearly different full-body designs in a 3x2 grid: tall and lanky,
> barrel-chested, top-heavy, bottom-heavy, hunched, upright. Neutral standing pose, flat light grey
> background, small number under each. 3:2.

**Round 2: refine** (attach your pick)
> Take design #N. Show 4 variations side by side: vary the head/face, the hands, and the colour
> split between teal enamel, brass and rust. Same body shape. Full body, flat light grey background,
> small number under each. 3:2.

**Round 3: turnaround** (attach your final pick)
> Character turnaround sheet of exactly this robot, for 3D modelling. Four full-body views in one
> row, left to right: front, left side (facing left), back, right side (facing right). Same height
> and scale in every view, feet on the same line. Relaxed A-pose: arms angled down and away from the
> body, not touching it. Orthographic camera, no perspective. Flat even lighting, no cast shadows,
> plain flat light grey background, wide empty gap between views. No text, no labels. 21:9.

---

## 3. The Persistence (vehicle, the hero locomotive)

The little engine at the end of the current level, redesigned properly as the hero vehicle: the
thing Juno is trying to get running again so the town can leave.

**Round 1: explore**
> [style block]
> Concept exploration sheet for a vehicle: the Persistence, a small, brave frontier steam-and-
> clockwork locomotive, the heart of the town. It has a giant wind-up key mounted on its boiler as
> well as a smokestack. Stubby and characterful, like a toy train scaled up, with a big round
> headlamp that reads like a face. Show 6 clearly different designs in a 3x2 grid, all in the same
> three-quarter front view: different boiler shapes, cab shapes, smokestacks and key placement.
> Teal, brass and rust palette. Flat light grey background, small number under each. 3:2.

**Round 2: refine** (attach your pick)
> Take design #N. Show 4 variations of it in the same three-quarter view: vary the cab roof, the
> cowcatcher and the wheel arrangement, keep the boiler and the key. Flat light grey background,
> small number under each. 3:2.

**Round 3: turnaround** (attach your final pick)
> Vehicle turnaround sheet of exactly this locomotive, for 3D modelling. Four views in one row,
> left to right: front, left side, back, right side. Same scale in every view, wheels on the same
> ground line. Orthographic camera, no perspective, side views perfectly side-on. No rails, no
> smoke, no steam. Flat even lighting, no cast shadows, plain flat light grey background, wide empty
> gap between views. No text, no labels. 21:9.

(Rails, smoke and steam come later in Godot. A side view will be long, so 21:9 gives it room.)

---

## 4. Brass Junction Station (building)

The town's station house and clock tower: the landmark you see from everywhere in the level.

**Round 1: explore**
> [style block]
> Concept exploration sheet for a building: Brass Junction Station, the small railway station of a
> frontier desert town, with a clock tower whose clock has stopped. Two storeys plus the tower.
> Adobe and timber walls, a curved riveted metal roof, a covered platform awning on iron posts,
> brass clockwork visible behind the clock face. Show 6 clearly different designs in a 3x2 grid,
> all in the same three-quarter view from slightly above: vary the tower placement, roof shapes and
> awning. Sitting on a simple flat base, no surrounding scenery, flat light grey background, small
> number under each. 3:2.

**Round 2: refine** (attach your pick)
> Take design #N. Show 4 variations in the same view: vary the clock tower top, the windows and the
> sign above the door (no readable text on the sign, just a shape). Flat light grey background,
> small number under each. 3:2.

**Round 3: turnaround** (attach your final pick)
> Building turnaround sheet of exactly this station, for 3D modelling. Four views in one row, left
> to right: front, left side, back, right side. Eye-level orthographic views, no perspective, same
> scale in every view, all standing on the same ground line, on a simple flat base. No people, no
> trains, no scenery. Flat even lighting, no cast shadows, plain flat light grey background, wide
> empty gap between views. No text. 21:9.

---

## Why the turnaround rules matter (for Tripo)

- **Same scale and ground line** in every view, or Tripo stretches the model.
- **Orthographic, flat light, no shadows**: shadows get painted into the texture.
- **A-pose with a gap under the arms**: otherwise the arms fuse to the body and the rig can't move them.
- **No text or labels**: Tripo tries to model them.
- If one view in a sheet comes out wrong (a side view that's mirrored or a different design), I can
  use just the front plus the good views. Front plus one side is the minimum.
