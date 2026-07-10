// Outfit tile generation tool — local web UI for generating, reviewing, and
// approving the catalog tile images one by one. Ported from HairAI's
// tools/hairstyle-image-gen/server.js.
//
// Approved images are copied straight into assets/icons/catalog/ so the app
// picks them up on next build. Progress persists in progress.json.
//
// Setup:  npm install            (express + dotenv)
//         echo "LAOZHANG_API_KEY=sk-..." > .env
// Run:    node server.js         then open http://localhost:3001
const path = require('path');
const fs = require('fs');
const express = require('express');
const sharp = require('sharp');
require('dotenv').config({ path: path.join(__dirname, '.env') });

// Every generated image is normalized before preview/approval so what you
// approve is byte-identical to what ships: center-crop to square, resize to
// TILE_SIZE, encode WebP. The model does NOT guarantee square output (the
// prompt only asks for 1:1), and raw ~1024px photoreal PNGs would add
// 150MB+ of app bundle across 143 tiles; 512px WebP is retina-crisp at the
// 80dp render size (~240 physical px) and ~40KB per tile.
const TILE_SIZE = 512;
const WEBP_QUALITY = 84;

const PORT = 3001;
const TOOL_DIR = __dirname;
const REPO_ROOT = path.resolve(TOOL_DIR, '..', '..');
const CATALOG_PATH = path.join(REPO_ROOT, 'lib', 'data', 'outfit_catalog.dart');
const FINAL_DIR = path.join(REPO_ROOT, 'assets', 'icons', 'catalog');
const PENDING_DIR = path.join(TOOL_DIR, 'pending');
const PROGRESS_PATH = path.join(TOOL_DIR, 'progress.json');

const API_URL = 'https://api.laozhang.ai/v1/chat/completions';
const MODEL = 'gemini-2.5-flash-image';

// Default mannequin/model gender per category (toggleable per item in the UI).
const CATEGORY_GENDER = {
  'Trending': 'female',
  'Date Night': 'female',
  'Work & Office': 'female',
  'Everyday Casual': 'female',
  'Night Out': 'female',
  'Dresses & Events': 'female',
  'Vacation & Summer': 'female',
  'Streetwear': 'female',
  'Sport & Athleisure': 'female',
  'Cozy & Winter': 'female',
  'Men Casual': 'male',
  'Men Sharp': 'male',
};

// --- Catalog parsing ------------------------------------------------------
// The slug is taken from each entry's previewImage basename so the generated
// file name always matches what the app loads.

function unescapeDartString(s) {
  return s.replace(/\\(.)/g, (_, c) => {
    if (c === 'n') return '\n';
    if (c === 't') return '\t';
    if (c === 'r') return '\r';
    return c;
  });
}

function parseCatalog() {
  const src = fs.readFileSync(CATALOG_PATH, 'utf8');
  const entries = [];
  // Handles both quote styles and apostrophes inside double-quoted strings
  // (e.g. "a men's classic navy suit").
  const re = /OutfitData\(\s*name:\s*(['"])((?:\\.|(?!\1).)*)\1,\s*category:\s*(['"])((?:\\.|(?!\3).)*)\3,\s*previewImage:\s*(['"])((?:\\.|(?!\5).)*)\5,\s*prompt:\s*(['"])((?:\\.|(?!\7).)*)\7/gs;
  let m;
  while ((m = re.exec(src)) !== null) {
    const name = unescapeDartString(m[2]).replace(/\s+/g, ' ').trim();
    const category = unescapeDartString(m[4]).replace(/\s+/g, ' ').trim();
    const previewImage = unescapeDartString(m[6]).replace(/\s+/g, '');
    const prompt = unescapeDartString(m[8]).replace(/\s+/g, ' ').trim();
    const slug = path.basename(previewImage, path.extname(previewImage));
    entries.push({ slug, name, category, prompt });
  }
  return entries;
}

// --- Progress state -------------------------------------------------------

function loadProgress(catalog) {
  let existing = {};
  if (fs.existsSync(PROGRESS_PATH)) {
    try {
      const arr = JSON.parse(fs.readFileSync(PROGRESS_PATH, 'utf8'));
      for (const r of arr) existing[r.slug] = r;
    } catch (e) {
      console.warn('progress.json unreadable, starting fresh:', e.message);
    }
  }

  const records = catalog.map((entry) => {
    const prev = existing[entry.slug];
    // An image already in assets/icons/catalog counts as approved.
    const finalExists =
        fs.existsSync(path.join(FINAL_DIR, `${entry.slug}.webp`));
    return {
      slug: entry.slug,
      name: entry.name,
      category: entry.category,
      status: prev?.status ?? (finalExists ? 'approved' : 'pending'),
      gender: prev?.gender ?? CATEGORY_GENDER[entry.category] ?? 'female',
      finalImagePath: prev?.finalImagePath ??
        (finalExists ? `assets/icons/catalog/${entry.slug}.webp` : null),
    };
  });

  writeProgress(records);
  return records;
}

function writeProgress(records) {
  fs.writeFileSync(PROGRESS_PATH, JSON.stringify(records, null, 2));
}

// --- Prompt ---------------------------------------------------------------
// Photoreal editorial lookbook style: outfits sell on fabric, drape, and
// color, so tiles are photographic (unlike HairAI's vector mannequin, which
// works for hair silhouettes). Faceless framing (cropped at the chin) keeps
// the catalog consistent and lets users project themselves onto the look.

function buildPrompt(outfitPrompt, gender) {
  const body = gender === 'male'
    ? 'male fashion model with a light natural skin tone, athletic build, and broad shoulders'
    : 'female fashion model with a light natural skin tone, slim softly feminine figure, subtle natural curves, delicate shoulders, and long loose natural brunette hair visible over the shoulders, brown hair not red or blonde';
  return `Professional fashion lookbook photograph, full-body studio shot of a ${body}, wearing ${outfitPrompt}. FRAMING: strict chin-cropped outfit catalog tile — the top edge of the image must cut through the lower face at the mouth/chin line, never showing eyes, eyebrows, forehead, or a full face. Do not blur the face; crop it out. Chin/neck down to shoes, with the complete outfit and footwear clearly in frame. Relaxed natural standing pose, body centered, figure filling about 96% of the frame height with minimal empty background — consistent tight framing across all images, like tiles in a fashion catalog. Seamless soft warm-grey studio backdrop (#EDEAE6) filling the entire square edge to edge with no white borders, no side gutters, no margins, no inset photo frame, and no letterboxing, plus a subtle natural floor shadow and soft diffused editorial lighting. Photorealistic fabric texture, drape, and true-to-description colors — the outfit is the hero of the image. Square 1:1 composition, edge-to-edge full-canvas image. No visible eyes, no blurred eyes, no full face, no text, no logos, no brand marks, no watermarks.`;
}

// --- Image extraction (copied verbatim from HairAI server.js) --------------

function extractImageBase64(content) {
  if (typeof content === 'string') {
    return extractFromString(content);
  }
  if (Array.isArray(content)) {
    const found = [];
    for (const part of content) {
      if (!part || typeof part !== 'object') continue;
      let img = null;
      if (part.type === 'image' && typeof part.image === 'string') {
        img = clean(part.image);
      } else if (part.type === 'image_url' && part.image_url?.url) {
        img = extractFromDataUri(part.image_url.url);
      } else if (part.type === 'inline_data' && typeof part.data === 'string') {
        img = clean(part.data);
      }
      if (img) found.push(img);
    }
    return found.length ? found[found.length - 1] : null;
  }
  if (content && typeof content === 'object' && typeof content.image === 'string') {
    return clean(content.image);
  }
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
  if (!apiKey) throw new Error('LAOZHANG_API_KEY not set — create a .env file with it.');

  const payload = {
    model: MODEL,
    stream: false,
    messages: [
      { role: 'user', content: [{ type: 'text', text: prompt }] },
    ],
  };

  let res;
  try {
    res = await fetch(API_URL, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${apiKey.trim()}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });
  } catch (e) {
    throw new Error(`Network error calling laozhang: ${e.message}`);
  }

  const rawText = await res.text();
  if (!res.ok) {
    throw new Error(`laozhang API ${res.status}: ${rawText.slice(0, 800)}`);
  }

  let json;
  try { json = JSON.parse(rawText); }
  catch { throw new Error(`Non-JSON response: ${rawText.slice(0, 500)}`); }

  const content = json?.choices?.[0]?.message?.content;
  if (!content) {
    throw new Error(`No content in response. Full body: ${rawText.slice(0, 800)}`);
  }
  const b64 = extractImageBase64(content);
  if (!b64) {
    const preview = typeof content === 'string' ? content.slice(0, 500) : JSON.stringify(content).slice(0, 500);
    throw new Error(`Model returned text instead of an image: ${preview}`);
  }
  return b64;
}

// --- Server ---------------------------------------------------------------

function ensureDirs() {
  fs.mkdirSync(PENDING_DIR, { recursive: true });
  fs.mkdirSync(FINAL_DIR, { recursive: true });
}
ensureDirs();

process.on('uncaughtException', (err) => {
  console.error('[uncaughtException]', err);
});
process.on('unhandledRejection', (err) => {
  console.error('[unhandledRejection]', err);
});

const catalog = parseCatalog();
console.log(`Parsed ${catalog.length} outfits from catalog.`);
if (catalog.length !== 143) {
  console.warn(`WARNING: expected 143 entries, got ${catalog.length}.`);
}

let progress = loadProgress(catalog);
const catalogBySlug = Object.fromEntries(catalog.map((e) => [e.slug, e]));

function findRecord(slug) {
  return progress.find((r) => r.slug === slug);
}

const app = express();
app.use(express.json({ limit: '1mb' }));
app.use(express.static(path.join(TOOL_DIR, 'public')));

app.get('/api/styles', (req, res) => {
  res.json(progress);
});

app.get('/api/styles/:slug', (req, res) => {
  const rec = findRecord(req.params.slug);
  const entry = catalogBySlug[req.params.slug];
  if (!rec || !entry) return res.status(404).json({ error: 'not found' });
  const pendingExists =
      fs.existsSync(path.join(PENDING_DIR, `${rec.slug}.webp`));
  res.json({ ...rec, prompt: entry.prompt, hasPending: pendingExists });
});

app.post('/api/styles/:slug/gender', (req, res) => {
  const rec = findRecord(req.params.slug);
  if (!rec) return res.status(404).json({ error: 'not found' });
  const { gender } = req.body;
  if (gender !== 'male' && gender !== 'female') return res.status(400).json({ error: 'invalid gender' });
  rec.gender = gender;
  writeProgress(progress);
  res.json(rec);
});

// Center-crop to square + resize to TILE_SIZE + encode WebP. Returns the
// normalized buffer plus the raw dimensions the model actually produced.
async function normalizeTile(rawBuffer) {
  const meta = await sharp(rawBuffer).metadata();
  const normalized = await sharp(rawBuffer)
    .resize(TILE_SIZE, TILE_SIZE, { fit: 'cover', position: 'centre' })
    .webp({ quality: WEBP_QUALITY })
    .toBuffer();
  return { normalized, rawWidth: meta.width, rawHeight: meta.height };
}

app.post('/api/styles/:slug/generate', async (req, res) => {
  const rec = findRecord(req.params.slug);
  const entry = catalogBySlug[req.params.slug];
  if (!rec || !entry) return res.status(404).json({ error: 'not found' });

  try {
    ensureDirs();
    const fullPrompt = buildPrompt(entry.prompt, rec.gender);
    console.log(`[generate] ${rec.slug} (${rec.gender})`);
    const b64 = await callLaozhang(fullPrompt);
    const { normalized, rawWidth, rawHeight } =
        await normalizeTile(Buffer.from(b64, 'base64'));
    const outPath = path.join(PENDING_DIR, `${rec.slug}.webp`);
    fs.writeFileSync(outPath, normalized);
    const nonSquare = rawWidth !== rawHeight;
    console.log(
      `[generate] ${rec.slug} ok — model returned ${rawWidth}x${rawHeight}` +
      `${nonSquare ? ' (NON-SQUARE, center-cropped)' : ''}, ` +
      `normalized to ${TILE_SIZE}x${TILE_SIZE} webp (${Math.round(normalized.length / 1024)}kb)`
    );
    res.json({
      ok: true,
      pendingUrl: `/pending/${rec.slug}.webp?t=${Date.now()}`,
      rawWidth,
      rawHeight,
      nonSquare,
    });
  } catch (e) {
    console.error(`[generate] ${rec.slug} failed:`, e.message);
    res.status(500).json({ error: e.message });
  }
});

app.post('/api/styles/:slug/approve', (req, res) => {
  const rec = findRecord(req.params.slug);
  if (!rec) return res.status(404).json({ error: 'not found' });
  ensureDirs();
  const pendingPath = path.join(PENDING_DIR, `${rec.slug}.webp`);
  if (!fs.existsSync(pendingPath)) {
    return res.status(400).json({ error: `no pending image at ${pendingPath} — generate first` });
  }

  const finalPath = path.join(FINAL_DIR, `${rec.slug}.webp`);
  try {
    fs.copyFileSync(pendingPath, finalPath);
  } catch (e) {
    console.error(`[approve] copy failed for ${rec.slug}:`, e.message);
    return res.status(500).json({ error: `copy failed: ${e.message}` });
  }
  rec.status = 'approved';
  rec.finalImagePath = `assets/icons/catalog/${rec.slug}.webp`;
  writeProgress(progress);
  console.log(`[approve] ${rec.slug} -> ${finalPath}`);

  const nextIdx = progress.findIndex((r) => r.status === 'pending');
  res.json({ ok: true, record: rec, nextSlug: nextIdx >= 0 ? progress[nextIdx].slug : null });
});

app.post('/api/styles/:slug/skip', (req, res) => {
  const rec = findRecord(req.params.slug);
  if (!rec) return res.status(404).json({ error: 'not found' });
  rec.status = 'skipped';
  writeProgress(progress);
  const nextIdx = progress.findIndex((r) => r.status === 'pending');
  res.json({ ok: true, record: rec, nextSlug: nextIdx >= 0 ? progress[nextIdx].slug : null });
});

app.post('/api/styles/:slug/reset', (req, res) => {
  const rec = findRecord(req.params.slug);
  if (!rec) return res.status(404).json({ error: 'not found' });
  rec.status = 'pending';
  writeProgress(progress);
  res.json({ ok: true, record: rec });
});

app.get('/pending/:file', (req, res) => {
  const file = req.params.file;
  if (!/^[a-z0-9-]+\.webp$/.test(file)) return res.status(400).send('bad name');
  const p = path.join(PENDING_DIR, file);
  if (!fs.existsSync(p)) return res.status(404).send('not found');
  res.sendFile(p);
});

app.get('/final/:file', (req, res) => {
  const file = req.params.file;
  if (!/^[a-z0-9-]+\.webp$/.test(file)) return res.status(400).send('bad name');
  const p = path.join(FINAL_DIR, file);
  if (!fs.existsSync(p)) return res.status(404).send('not found');
  res.sendFile(p);
});

app.get('/download/:slug', (req, res) => {
  const slug = req.params.slug;
  if (!/^[a-z0-9-]+$/.test(slug)) return res.status(400).send('bad slug');
  const p = path.join(PENDING_DIR, `${slug}.webp`);
  if (!fs.existsSync(p)) return res.status(404).send('not found');
  res.download(p, `${slug}.webp`);
});

// Last-resort error handler: never let a route crash the process.
app.use((err, req, res, next) => {
  console.error('[express error]', err);
  if (res.headersSent) return next(err);
  res.status(500).json({ error: err.message || 'internal error' });
});

const server = app.listen(PORT, () => {
  console.log(`Outfit tile gen tool: http://localhost:${PORT}`);
});
server.on('error', (e) => {
  if (e.code === 'EADDRINUSE') {
    console.error(`Port ${PORT} already in use. Kill the other process (e.g. \`lsof -ti:${PORT} | xargs kill\`) and retry.`);
    process.exit(1);
  }
  console.error('[server error]', e);
});
