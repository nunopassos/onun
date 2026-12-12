# Ferris wheel caravan: four views for a max-quality build (Gemini prompts)

Source: `asset-lab/concepts/ferris_caravan/source.png`

1. Attach the source and paste the **main view** prompt. Gemini's result becomes the "side" view.
2. Attach that result and paste the **opposite side**, **left end** and **right end** prompts, one at a time.
3. Send me the four images, named like `ferris-caravan-side.png`, `ferris-caravan-opposite-side.png`, `ferris-caravan-left-end.png` and `ferris-caravan-right-end.png`.

This drawing is already side-on, which helps. But it is a faded sepia ink sketch, so the main prompt's real job is to bring back full colour and drop the ink lines; the builder copies whatever colours it sees.

Two other changes on purpose:
- The loose trunks on the ground are left out. On the ground they would merge into the model as odd lumps. The trunks on the deck stay.
- The flags hang at rest instead of streaming in the wind, so they build as solid shapes.

---

## Main view (long side)

```
Recreate this exact Ferris wheel caravan as a full-colour 3D-model reference image: the whole thing seen exactly from its long side, straight-on and level, like the drawing, centred and filling the frame from the top of the wheel to the wheel bottoms with a little margin. Keep every detail identical: a long wooden wagon bed on spoked wooden wheels with brass hubs (big wheels in the middle, smaller ones at the ends); at the left end a little ticket booth with a curved gilded roof crest bearing a crescent moon, a red-and-ivory striped scalloped awning, a TICKETS sign over a service window, and wooden steps with a brass railing; in the middle a tall Ferris wheel on an A-frame of red painted beams with gold stars, a golden sun face at the hub, brass spokes and rim, and eight hanging gondolas with striped scalloped canopies; a carved wooden railing along the deck; at the right end a draped ivory canopy on brass poles with wooden trunks under it and wooden steps down; brass lamp posts with glowing lanterns at both ends; strings of pennant bunting between the poles and the top of the wheel. Leave out the loose trunks on the ground; keep only those on the deck. Flags and bunting hang down at rest, not blowing. Full, rich, saturated colours, not sepia: deep red, saffron gold, sage and teal green, warm ivory, polished brass, warm wood. Flat, even, shadowless studio lighting, lanterns softly lit. Clean painted textures with no ink outlines, no line art and no sketch hatching. Plain solid light-grey background, no ground, no floor shadow, no other text. Highest resolution, square image.
```

## Opposite side

```
Same caravan, same scale, same rich colours and same lighting as the attached image, seen exactly from the opposite long side (camera rotated 180 degrees around it), straight-on and level, so the ticket booth is now on the right and the draped canopy on the left. The Ferris wheel looks the same from this side, with the sun face at the hub and all eight gondolas. Show the back of the ticket booth with a small door, the far side of the deck railing, and the trunks under the canopy from behind. Every detail must match the attached view. Wheel bottoms on the same line and at the same size. Plain solid light-grey background, no ground, no shadows, no ink lines, no text. Square image, highest resolution.
```

## Left end (ticket booth end)

```
Same caravan, same scale, same rich colours and same lighting as the attached image, seen exactly from its left end (camera rotated 90 degrees around it, looking at the ticket booth end), straight-on and level. The wagon is narrow from here: the ticket booth with its striped awning and moon crest in front, the steps and brass railing, the two end wheels on each side, the lamp posts with lanterns, and behind it the Ferris wheel seen edge-on as a tall thin ring on its A-frame legs, with the gondolas hanging from both sides of the ring. Every detail must match the attached view. Plain solid light-grey background, no ground, no shadows, no ink lines, no text. Square image, highest resolution.
```

## Right end (canopy end)

```
Same caravan, same scale, same rich colours and same lighting as the attached image, seen exactly from its right end (camera rotated 90 degrees the other way, looking at the draped-canopy end), straight-on and level. The wagon is narrow from here: the draped ivory canopy on its brass poles and the trunks under it in front, the wooden steps coming down, the end wheels on each side, the lamp posts with lanterns, and behind it the Ferris wheel seen edge-on as a tall thin ring on its A-frame legs, with the gondolas hanging from both sides of the ring. Every detail must match the attached view. Plain solid light-grey background, no ground, no shadows, no ink lines, no text. Square image, highest resolution.
```

---

## Check before sending
- The colours are rich and the image is not sepia; this matters most for this one.
- No ink outlines or hatching are left.
- Same size and position in all four, with the wheel bottoms on the same line.
- Straight-on views, not three-quarter angles.
- In the end views, the Ferris wheel is a thin edge-on ring, not a full circle.
- No loose trunks on the ground.
