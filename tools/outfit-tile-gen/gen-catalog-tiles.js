// Standalone one-shot generator for the outfit catalog tile previews.
// Parses lib/data/outfit_catalog.dart (single source of truth) and renders
// one tile PNG per outfit in the SAME flat-vector mannequin style as HairAI's
// catalog tiles, adapted for full-body outfits. API plumbing copied verbatim
// from HairAI's tools/hairstyle-image-gen/gen-featured.js.
//
// Setup:  echo "LAOZHANG_API_KEY=sk-..." > .env && npm init -y && npm i dotenv
// Usage:  node gen-catalog-tiles.js            # generate all missing tiles
//         node gen-catalog-tiles.js Trending   # only one category
//
// Output PNGs land in ./output/ named after each entry's previewImage
// basename (e.g. trending-old-money.png). Review, then copy into
// ../../assets/icons/catalog/.
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const sharp = require('sharp');

// Keep in sync with server.js: normalize every image to a square TILE_SIZE
// webp (the model does not guarantee square output, and raw PNGs are too
// heavy to bundle).
const TILE_SIZE = 512;
const WEBP_QUALITY = 84;

const API_URL = 'https://api.laozhang.ai/v1/chat/completions';
const MODEL = 'gemini-2.5-flash-image'; // same model as the HairAI tiles
const OUT_DIR = path.join(__dirname, 'output');
const CATALOG_PATH = path.join(
  __dirname, '..', '..', 'lib', 'data', 'outfit_catalog.dart'
);

// Categories rendered on a masculine mannequin.
const MALE_CATEGORIES = new Set(['Men Casual', 'Men Sharp']);

// --- Parse the Dart catalog ------------------------------------------------
// Extracts { slug, name, category, prompt } for every OutfitData entry.
function parseCatalog() {
  const src = fs.readFileSync(CATALOG_PATH, 'utf8');
  const entries = [];
  const re = /OutfitData\(\s*name:\s*(['"])((?:\\.|(?!\1).)*)\1,\s*category:\s*(['"])((?:\\.|(?!\3).)*)\3,\s*previewImage:\s*(['"])((?:\\.|(?!\5).)*)\5,\s*prompt:\s*(['"])((?:\\.|(?!\7).)*)\7/gs;
  let m;
  while ((m = re.exec(src)) !== null) {
    const unescape = (s) => s.replace(/\\'/g, "'").replace(/\\"/g, '"').replace(/\s+/g, ' ').trim();
    const preview = unescape(m[6]).replace(/\s+/g, '');
    entries.push({
      name: unescape(m[2]),
      category: unescape(m[4]),
      slug: path.basename(preview, path.extname(preview)),
      prompt: unescape(m[8]),
    });
  }
  return entries;
}

// --- Prompt template — photoreal editorial lookbook, faceless (chin-down).
// Must stay in sync with buildPrompt() in server.js (the web UI is the
// primary tool; this CLI is the batch fallback).
function buildPrompt(outfitPrompt, isMale) {
  const body = isMale
    ? 'male fashion model with a light natural skin tone, athletic build, and broad shoulders'
    : 'female fashion model with a light natural skin tone, slim softly feminine figure, subtle natural curves, delicate shoulders, and long loose natural brunette hair visible over the shoulders, brown hair not red or blonde';
  return `Professional fashion lookbook photograph, full-body studio shot of a ${body}, wearing ${outfitPrompt}. FRAMING: strict chin-cropped outfit catalog tile — the top edge of the image must cut through the lower face at the mouth/chin line, never showing eyes, eyebrows, forehead, or a full face. Do not blur the face; crop it out. Chin/neck down to shoes, with the complete outfit and footwear clearly in frame. Relaxed natural standing pose, body centered, figure filling about 96% of the frame height with minimal empty background — consistent tight framing across all images, like tiles in a fashion catalog. Seamless soft warm-grey studio backdrop (#EDEAE6) filling the entire square edge to edge with no white borders, no side gutters, no margins, no inset photo frame, and no letterboxing, plus a subtle natural floor shadow and soft diffused editorial lighting. Photorealistic fabric texture, drape, and true-to-description colors — the outfit is the hero of the image. Square 1:1 composition, edge-to-edge full-canvas image. No visible eyes, no blurred eyes, no full face, no text, no logos, no brand marks, no watermarks.`;
}

// --- Image extraction (copied verbatim from HairAI gen-featured.js) --------
function extractImageBase64(content) {
  if (typeof content === 'string') return extractFromString(content);
  if (Array.isArray(content)) {
    const found = [];
    for (const part of content) {
      if (!part || typeof part !== 'object') continue;
      let img = null;
      if (part.type === 'image' && typeof part.image === 'string') img = clean(part.image);
      else if (part.type === 'image_url' && part.image_url?.url) img = extractFromDataUri(part.image_url.url);
      else if (part.type === 'inline_data' && typeof part.data === 'string') img = clean(part.data);
      if (img) found.push(img);
    }
    return found.length ? found[found.length - 1] : null;
  }
  if (content && typeof content === 'object' && typeof content.image === 'string') return clean(content.image);
  return null;
}
function extractFromString(content) {
  const marker = 'base64,';
  const idx = content.indexOf(marker);
  if (idx !== -1) {
    const rest = content.substring(idx + marker.length);
    let end = rest.length;
    for (const d of [')', ']', '"', "'", '\n', ' ']) {
      const i = rest.indexOf(d);
      if (i !== -1 && i < end) end = i;
    }
    const b = rest.substring(0, end);
    if (isValidBase64(b)) return clean(b);
  }
  const md = content.match(/!\[.*?\]\(\s*data:image\/[^;]+;base64,([A-Za-z0-9+/=\s]+)\s*\)/);
  if (md) return clean(md[1]);
  const du = content.match(/data:image\/[^;]+;base64,([A-Za-z0-9+/=\s]+)/);
  if (du) return clean(du[1]);
  return null;
}
function extractFromDataUri(url) {
  if (!url.startsWith('data:image')) return null;
  const parts = url.split('base64,');
  return parts.length === 2 ? clean(parts[1]) : null;
}
function clean(s) {
  let c = s.trim();
  if (c.includes('base64,')) c = c.split('base64,')[1];
  return c.replace(/\s/g, '');
}
function isValidBase64(s) {
  if (!s) return false;
  const c = s.replace(/\s/g, '');
  return /^[A-Za-z0-9+/]*={0,2}$/.test(c) && c.length > 0;
}

async function callLaozhang(prompt) {
  const apiKey = process.env.LAOZHANG_API_KEY;
  if (!apiKey) throw new Error('LAOZHANG_API_KEY not set in .env');
  const payload = { model: MODEL, stream: false, messages: [{ role: 'user', content: [{ type: 'text', text: prompt }] }] };
  const res = await fetch(API_URL, {
    method: 'POST',
    headers: { Authorization: `Bearer ${apiKey.trim()}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  const rawText = await res.text();
  if (!res.ok) throw new Error(`laozhang API ${res.status}: ${rawText.slice(0, 500)}`);
  const json = JSON.parse(rawText);
  const content = json?.choices?.[0]?.message?.content;
  if (!content) throw new Error(`No content in response: ${rawText.slice(0, 300)}`);
  const b64 = extractImageBase64(content);
  if (!b64) throw new Error('Model returned text instead of an image');
  return b64;
}

(async () => {
  const onlyCategory = process.argv[2] || null;
  const entries = parseCatalog();
  if (!entries.length) {
    console.error('No OutfitData entries parsed — check outfit_catalog.dart format.');
    process.exit(1);
  }
  const targets = onlyCategory
    ? entries.filter((e) => e.category.toLowerCase() === onlyCategory.toLowerCase())
    : entries;
  console.log(`Parsed ${entries.length} outfits; generating ${targets.length}${onlyCategory ? ` in "${onlyCategory}"` : ''}.`);

  fs.mkdirSync(OUT_DIR, { recursive: true });
  let ok = 0, skip = 0, fail = 0;
  for (const outfit of targets) {
    const outPath = path.join(OUT_DIR, `${outfit.slug}.webp`);
    if (fs.existsSync(outPath)) {
      skip++;
      console.log(`[skip] ${outfit.slug} already exists`);
      continue;
    }
    try {
      console.log(`[generate] ${outfit.slug} (${outfit.category}) ...`);
      const isMale = MALE_CATEGORIES.has(outfit.category);
      const b64 = await callLaozhang(buildPrompt(outfit.prompt, isMale));
      const raw = Buffer.from(b64, 'base64');
      const meta = await sharp(raw).metadata();
      const normalized = await sharp(raw)
        .resize(TILE_SIZE, TILE_SIZE, { fit: 'cover', position: 'centre' })
        .webp({ quality: WEBP_QUALITY })
        .toBuffer();
      fs.writeFileSync(outPath, normalized);
      ok++;
      const nonSquare = meta.width !== meta.height;
      console.log(
        `[generate] ${outfit.slug} ok -> ${outPath} ` +
        `(model ${meta.width}x${meta.height}${nonSquare ? ' NON-SQUARE, center-cropped' : ''}, ` +
        `${Math.round(normalized.length / 1024)}kb webp)`
      );
    } catch (e) {
      fail++;
      console.error(`[generate] ${outfit.slug} FAILED: ${e.message}`);
    }
    await new Promise((r) => setTimeout(r, 2000)); // be gentle on the API
  }
  console.log(`Done. ok=${ok} skip=${skip} fail=${fail}. Review images in output/, then copy into assets/icons/catalog/.`);
})();
