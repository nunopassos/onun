"""Put images side by side in one row. Usage: Blender -b --python row.py -- OUT.png IN1 IN2 ..."""
import bpy, sys, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
ims = []
for p in a[1:]:
    im = bpy.data.images.load(p); w, h = im.size
    ims.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4))
H = max(i.shape[0] for i in ims)
row = np.concatenate([np.pad(i, ((0, H - i.shape[0]), (0, 0), (0, 0)), constant_values=1) for i in ims], axis=1)
out = bpy.data.images.new("row", row.shape[1], H, alpha=False)
out.pixels[:] = row.ravel(); out.filepath_raw = a[0]; out.file_format = "PNG"; out.save()
