import sharp from 'sharp'; import fs from 'fs';
for (const f of process.argv.slice(2)) { const buf = await sharp(f).png({ palette: true, quality: 90, colours: 256, dither: 0.6, compressionLevel: 9 }).toBuffer(); fs.writeFileSync(f, buf); const m = await sharp(f).metadata(); console.log(f, buf.length, m.width, m.height, m.channels); }
