"""Boost colour saturation of images (keeps the plain background grey).
Usage: Blender -b --factory-startup --python saturate.py -- FACTOR IN.png OUT.png [IN2 OUT2 ...]"""
import bpy, sys, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
k = float(a[0])
for src, dst in zip(a[1::2], a[2::2]):
    im = bpy.data.images.load(src); w, h = im.size
    px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
    rgb = px[..., :3]; grey = rgb.mean(axis=2, keepdims=True)
    rgb[:] = np.clip(grey + (rgb - grey) * k, 0, 1)
    out = bpy.data.images.new("o", w, h, alpha=True); out.pixels[:] = px.ravel()
    out.filepath_raw = dst; out.file_format = "PNG"; out.save()
    print("SATURATED", dst)
