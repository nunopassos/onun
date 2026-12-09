# Concept lab: prompt pack

A new world, found from scratch, then built out as characters, vehicles and architecture.
You make the images in Gemini (Nano Banana). I turn the picks into 3D with Tripo, clean them
in Blender and show them on a Godot turntable.

## Stage 1. Find the world

Generate one key image for each direction below, in a separate Gemini chat per direction. Each
image shows a building, a vehicle and a person together, so you judge all three at once. Pick the
one or two that excite you, or mix them ("A's buildings with E's colours").

Paste this before each direction:

> Key art for an original game world, one wide establishing shot. In the scene: one distinctive
> building, one vehicle in motion, and one character in the foreground, all clearly visible and
> designed in the same visual language. Stylised 3D look, readable shapes, strong silhouettes,
> cinematic light. No text. 16:9. The world:

**A. Salt Sailors.** A dried-up ocean floor, white salt flats and old shipwrecks. People sail
land-yachts on wheels and skis across the salt. Houses are built from upturned hulls and crystal.
Sun-bleached linen, cobalt blue, rope, brass.

**B. Undergrowth.** Tiny people living at insect scale in a wild garden. Vehicles are made from
seed pods, beetle shells and dandelion fluff. Towns hang inside roots and mushroom caps.
Lush greens, amber light, dew.

**C. Monsoon Deco.** An art deco city where it never stops raining. Flooded avenues, canal trams,
umbrella-roofed towers, neon reflected in water. Chrome, jade, wet black stone, warm windows.

**D. Iron Tundra.** A frozen frontier crossed by walking icebreakers on giant legs. Domed towns of
corrugated steel and fur, smoke from chimneys, aurora overhead. Rust orange, ice blue, felt, rivets.

**E. Soft Future.** A 1970s idea of the future that came true: inflatable buildings, rounded
pastel vehicles, a gentle orbital colony with gardens. Peach, mint, cream, glossy plastic.

**F. Paper Kingdom.** A world folded from paper and card: pop-up cities, origami vehicles,
characters with visible folds and cut edges. Off-white, ink black, one strong red.

**Your own:** "A world where ______." Write one sentence: what is strange about it, what people
ride, what they build with.

Not sure? Ask Gemini for six more directions: "Suggest 6 more original game worlds in this
format, each very different from these", then generate the ones you like.

## Stage 2. Lock the design language

In the chat of the world you picked, attach your favourite image and send:

> Design language sheet for this world. Show: a row of 6 colour swatches; 3 basic shape ideas
> that everything is built from (for example arches, domes, wedges); 4 material close-ups; small
> sketches of 2 more buildings, 2 more vehicles and 3 more characters in the same style. Flat light
> grey background. No text except the swatch row. 3:2.

Then ask Gemini to describe it so the style can be reused:

> Describe this world's visual style in one paragraph I can paste at the start of future prompts:
> look, shapes, palette, materials, mood, and what to avoid.

Paste that paragraph here. I'll tighten it into the **style block** used for everything after this.

## Stage 3. Develop the assets

Start with four: a hero character, a second character who is very different (another age, body
type or a non-human), one vehicle and one building. Use one Gemini chat per asset, all three
rounds in the same chat. Start round 1 with the style block.

**Round 1: explore**
> [style block]
> Concept exploration sheet for a [character / vehicle / building]: [one or two sentences: who or
> what it is, what it does, what makes it special]. Show 6 clearly different designs in a 3x2 grid,
> each a different silhouette idea. [Characters: full body, neutral standing pose.] [Vehicles and
> buildings: all in the same three-quarter view.] Flat light grey background, a small number under
> each design. 3:2.

**Round 2: refine** (attach your pick)
> Take design #N [with the ___ from #M]. Show 4 variations of just that design: vary [the head and
> clothing / the cab and wheels / the roof and entrance], keep everything else the same. Flat light
> grey background, small number under each. 3:2.

**Round 3: turnaround** (attach your final pick)
> Turnaround sheet of exactly this design, for 3D modelling. Four views in one row, left to right:
> front, left side, back, right side. Same scale in every view, standing on the same ground line.
> Orthographic camera, no perspective. Flat even lighting, no cast shadows, plain flat light grey
> background, wide empty gap between views. No text, no labels. 21:9.
>
> For characters add: Relaxed A-pose, arms angled about 30 degrees down and away from the body,
> hands open and empty, legs slightly apart, nothing overlapping the body.
> For vehicles add: side views perfectly side-on, no smoke, dust or motion effects.
> For buildings add: on a simple flat base, no people or scenery.

Drop each sheet here with a one-line note, such as "hero, explore, I like #4 with #2's hat".

## Tips

- If a result drifts, fix it in the same chat in plain words: "same design, but remove the text
  and make the background flat grey". Small fixes beat re-rolling.
- Turnaround rules matter for 3D: same scale and ground line (or the model stretches), flat light
  (or shadows get painted into the texture), arms away from the body (or the rig can't move them),
  no text (or Tripo models it). Front plus one good side view is the minimum I need.
- Props a character holds (a weapon, a lantern, a tool) are better as their own asset.
