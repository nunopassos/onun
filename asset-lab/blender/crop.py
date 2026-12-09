"""Cut a region out of a concept sheet and pad it onto a square light-grey canvas.
Usage: Blender -b --factory-startup --python crop.py -- IN.png OUT.png x0 y0 x1 y1   (pixels, top-left origin)"""
import bpy, sys, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
src, dst = a[0], a[1]; x0, y0, x1, y1 = map(int, a[2:6])
img = bpy.data.images.load(src)
w, h = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]  # top-down
cut = px[y0:y1, x0:x1]
ch, cw = cut.shape[:2]; side = int(max(ch, cw) * 1.12)
bg = cut[2:6, 2:6].reshape(-1, 4).mean(0)  # sheet background colour from the corner
canvas = np.tile(bg, (side, side, 1)).astype(np.float32)
oy, ox = (side - ch) // 2, (side - cw) // 2
canvas[oy:oy + ch, ox:ox + cw] = cut
out = bpy.data.images.new("out", side, side, alpha=False)
out.pixels[:] = canvas[::-1].ravel()
out.filepath_raw = dst; out.file_format = "PNG"; out.save()
print("CROP", dst, side)
