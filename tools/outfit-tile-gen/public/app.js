let records = [];
let currentSlug = null;
let currentDetail = null;
let generating = false;

function showError(msg) {
  const el = document.getElementById('global-err');
  el.textContent = msg;
  el.style.display = 'block';
}
function clearError() {
  const el = document.getElementById('global-err');
  el.textContent = '';
  el.style.display = 'none';
}

async function api(path, opts = {}) {
  let res;
  try {
    res = await fetch(path, opts);
  } catch (e) {
    throw new Error(`Cannot reach server at ${path} — is it running? (${e.message})`);
  }
  if (!res.ok) {
    let msg = `HTTP ${res.status}`;
    try { msg = (await res.json()).error || msg; } catch {}
    throw new Error(msg);
  }
  return res.json();
}

async function loadAll() {
  records = await api('/api/styles');
  renderSidebar();
  updateProgressBar();
  if (!currentSlug) {
    const firstPending = records.find((r) => r.status === 'pending');
    currentSlug = firstPending ? firstPending.slug : records[0].slug;
  }
  await loadCurrent();
}

function updateProgressBar() {
  const approved = records.filter((r) => r.status === 'approved').length;
  const total = records.length;
  document.getElementById('bar-fill').style.width = total ? `${(approved / total) * 100}%` : '0';
  document.getElementById('pct').textContent = `${approved} / ${total} approved`;
}

function renderSidebar() {
  const container = document.getElementById('sidebar');
  const byCat = {};
  for (const r of records) {
    (byCat[r.category] ||= []).push(r);
  }
  container.innerHTML = '';
  for (const cat of Object.keys(byCat)) {
    const h = document.createElement('div');
    h.className = 'cat';
    const approved = byCat[cat].filter((r) => r.status === 'approved').length;
    h.textContent = `${cat} — ${approved}/${byCat[cat].length}`;
    container.appendChild(h);
    const ul = document.createElement('ul');
    ul.className = 'list';
    for (const r of byCat[cat]) {
      const li = document.createElement('li');
      if (r.slug === currentSlug) li.className = 'active';
      li.innerHTML = `<span class="dot ${r.status}"></span><span class="style-name">${r.name}</span>`;
      li.onclick = () => { currentSlug = r.slug; renderSidebar(); loadCurrent(); };
      ul.appendChild(li);
    }
    container.appendChild(ul);
  }
}

async function loadCurrent() {
  if (!currentSlug) return;
  const editor = document.getElementById('editor');
  editor.innerHTML = '<p class="meta">Loading…</p>';
  try {
    currentDetail = await api(`/api/styles/${currentSlug}`);
    clearError();
    renderEditor();
  } catch (e) {
    showError(e.message);
    editor.innerHTML = `<p class="meta">Could not load style.</p>`;
  }
}

function renderEditor() {
  const d = currentDetail;
  const editor = document.getElementById('editor');
  const idx = records.findIndex((r) => r.slug === d.slug);
  editor.innerHTML = `
    <p class="meta">${d.category} — #${idx + 1} of ${records.length}</p>
    <h2>${d.name} <span class="status-pill ${d.status}">${d.status}</span></h2>
    <div class="prompt">${escapeHtml(d.prompt)}</div>

    <div class="row" style="margin-bottom: 14px;">
      <span class="meta">Gender:</span>
      <div class="toggle">
        <button id="g-f" class="${d.gender === 'female' ? 'on' : ''}">Female</button>
        <button id="g-m" class="${d.gender === 'male' ? 'on' : ''}">Male</button>
      </div>
    </div>

    <div class="row">
      <button id="btn-gen" class="primary">${d.hasPending ? 'Regenerate' : 'Generate'}</button>
      <button id="btn-approve" class="ok" ${d.hasPending ? '' : 'disabled'}>Approve &amp; Next</button>
      <button id="btn-skip">Skip</button>
      ${d.status !== 'pending' ? '<button id="btn-reset">Reset to Pending</button>' : ''}
      <button id="btn-download" ${d.hasPending ? '' : 'disabled'}>Download</button>
    </div>

    <div class="preview" id="preview">
      ${d.hasPending
        ? `<img src="/pending/${d.slug}.webp?t=${Date.now()}" alt="preview" />`
        : '<span class="empty">No image yet — click Generate.</span>'}
    </div>
    <div class="meta" id="dims"></div>
    <div class="err" id="err"></div>
  `;

  document.getElementById('g-f').onclick = () => setGender('female');
  document.getElementById('g-m').onclick = () => setGender('male');
  document.getElementById('btn-gen').onclick = generate;
  document.getElementById('btn-approve').onclick = approve;
  document.getElementById('btn-skip').onclick = skip;
  document.getElementById('btn-download').onclick = () => { window.location = `/download/${d.slug}`; };
  const resetBtn = document.getElementById('btn-reset');
  if (resetBtn) resetBtn.onclick = resetStatus;
}

function escapeHtml(s) {
  return s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

async function setGender(g) {
  if (generating) return;
  try {
    const rec = await api(`/api/styles/${currentSlug}/gender`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ gender: g }),
    });
    currentDetail.gender = rec.gender;
    const r = records.find((x) => x.slug === rec.slug);
    if (r) r.gender = rec.gender;
    renderEditor();
  } catch (e) {
    showError(e.message);
  }
}

async function generate() {
  if (generating) return;
  generating = true;
  clearError();
  const preview = document.getElementById('preview');
  preview.innerHTML = '<div class="spinner"></div>';
  document.getElementById('btn-gen').disabled = true;
  document.getElementById('btn-approve').disabled = true;
  try {
    const r = await api(`/api/styles/${currentSlug}/generate`, { method: 'POST' });
    await loadCurrent();
    // Show what the model actually returned; the preview is already the
    // normalized 512x512 webp, so a non-square raw was center-cropped.
    const dims = document.getElementById('dims');
    if (dims && r.rawWidth) {
      dims.textContent = `Model returned ${r.rawWidth}×${r.rawHeight}` +
        (r.nonSquare
          ? ' — NON-SQUARE, center-cropped to 512×512. Check nothing important was cut; regenerate if so.'
          : ' — normalized to 512×512 webp.');
      dims.style.color = r.nonSquare ? '#fbbf24' : '';
    }
  } catch (e) {
    showError('Generate failed: ' + e.message);
    document.getElementById('btn-gen').disabled = false;
  } finally {
    generating = false;
  }
}

async function approve() {
  try {
    const r = await api(`/api/styles/${currentSlug}/approve`, { method: 'POST' });
    await refreshRecords();
    if (r.nextSlug) { currentSlug = r.nextSlug; renderSidebar(); await loadCurrent(); }
    else { await loadCurrent(); }
  } catch (e) {
    showError(e.message);
  }
}

async function skip() {
  try {
    const r = await api(`/api/styles/${currentSlug}/skip`, { method: 'POST' });
    await refreshRecords();
    if (r.nextSlug) { currentSlug = r.nextSlug; renderSidebar(); await loadCurrent(); }
    else { await loadCurrent(); }
  } catch (e) {
    showError(e.message);
  }
}

async function resetStatus() {
  try {
    await api(`/api/styles/${currentSlug}/reset`, { method: 'POST' });
    await refreshRecords();
    await loadCurrent();
  } catch (e) {
    showError(e.message);
  }
}

async function refreshRecords() {
  records = await api('/api/styles');
  renderSidebar();
  updateProgressBar();
}

loadAll();
