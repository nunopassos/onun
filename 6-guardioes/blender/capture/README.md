# Dog scanning: photos to 3D (Apple Object Capture)

Turns a folder of photos of a real dog into a textured 3D model, on this Mac and for free.

## Phone-scan workflow

1. Pick a calm dog, standing or lying still, in soft, even daylight (overcast or shade, no hard sun).
2. Walk slowly around it, taking a photo about every 15–20° (about 20 per circle). Do three circles:
   - low, at paw height;
   - at the dog's shoulder height;
   - from above, looking down.
   That gives 50–70 photos. Each photo should overlap the previous one by most of the frame, and the whole dog should stay in shot.
3. Keep the camera settings steady and avoid blur. If the dog moves its head, retake that part of the circle.
4. Copy the photos to a folder on the Mac, e.g. `~/scans/dog1/`.

**Usage:** `./build_scan.sh ~/scans/dog1 ~/scans/dog1.usdz full` builds the model in about a minute. Other detail levels are `medium`, `raw` and `preview`.

## Notes

- The first run compiles the tool into `.build/`. It needs the Xcode licence accepted once (`sudo xcodebuild -license accept`).
- A photo-only scan has no true size or "up" direction. `compare_scan.py` lines a scan up with a reference model and scales it by overall length:
  `Blender -b -P compare_scan.py -- <reference.blend> <scan.usdz> <out_prefix>`
- `make_test_ring.py` renders a ring of speckled clay "photos" of a model, to test the pipeline without a dog.

## Test result (15 Dec 2026)

- **Input:** 54 renders (3 heights, every 20°) of the basedog Transmontano.
- **Time:** 40 s at `full` detail on the M4 Pro.
- **Output:** 26k triangles with a photo texture, 15.6 MB USDZ.
- **Accuracy:** after lining it up, the scan sits on average 0.6 mm from the original. 95 % of the surface is within 1.7 mm (the dog is 1.3 m long). The scan has 4 open edges. Fine creases come out slightly softened, and the thin ear flaps and tongue come through.
- See `previews/scan_test_side.png` and `previews/scan_test_threequarter.png` (left: original, right: scan).
