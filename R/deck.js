(function () {
  // ---------- navigation, progress, reveal ----------
  const slides = [...document.querySelectorAll(".slide")];
  const bar = document.getElementById("bar"), counter = document.getElementById("counter");
  let current = 0;
  const show = i => {
    current = i;
    bar.style.width = ((i + 1) / slides.length * 100) + "%";
    counter.textContent = (i + 1) + " / " + slides.length;
  };
  const io = new IntersectionObserver(entries => {
    entries.forEach(e => {
      if (e.isIntersecting) { e.target.classList.add("seen"); show(slides.indexOf(e.target)); }
    });
  }, { threshold: 0.55 });
  slides.forEach(s => io.observe(s));
  const go = i => slides[Math.max(0, Math.min(slides.length - 1, i))].scrollIntoView({ behavior: "smooth" });
  document.addEventListener("keydown", e => {
    if (e.target.tagName === "INPUT" && (e.key === "ArrowLeft" || e.key === "ArrowRight")) return;
    if (["ArrowDown", "ArrowRight", "PageDown", " "].includes(e.key)) { e.preventDefault(); go(current + 1); }
    if (["ArrowUp", "ArrowLeft", "PageUp"].includes(e.key)) { e.preventDefault(); go(current - 1); }
    if (e.key === "Home") { e.preventDefault(); go(0); }
    if (e.key === "End") { e.preventDefault(); go(slides.length - 1); }
  });
  show(0);

  // ---------- simulator ----------
  const D = window.SIM; if (!D) return;
  const B = D.budget, STEP = 5000, S = D.segments;
  const money = v => "$" + Math.round(v).toLocaleString("en-US");
  const short = v => Math.abs(v) >= 1e6 ? "$" + (v / 1e6).toFixed(1) + "M" : Math.abs(v) >= 1e3 ? "$" + Math.round(v / 1e3) + "K" : "$" + Math.round(v);
  const prof = (s, x) => s.margin * s.n * s.U * (1 - Math.exp(-(x / s.n) / s.h));
  const total = a => S.reduce((acc, s, i) => acc + prof(s, a[i]), 0);
  const names = Object.keys(D.presets);
  const ours = total(D.presets[names[0]]);
  let alloc = D.presets[names[0]].slice();

  const presetBox = document.getElementById("presets");
  names.forEach(n => {
    const b = document.createElement("button"); b.type = "button"; b.textContent = n;
    b.addEventListener("click", () => { alloc = D.presets[n].slice(); press(n); render(); });
    presetBox.appendChild(b);
  });
  const press = n => [...presetBox.children].forEach(b => b.setAttribute("aria-pressed", String(b.textContent === n)));

  const box = document.getElementById("sliders"), inputs = [], vals = [];
  S.forEach((s, i) => {
    const w = document.createElement("div"); w.className = "sl"; w.style.setProperty("--c", s.color);
    const id = "sl" + i;
    w.innerHTML = `<label for="${id}"><span>${s.name}</span><b></b></label>`;
    const inp = document.createElement("input");
    Object.assign(inp, { type: "range", id, min: 0, max: B, step: STEP, value: alloc[i] });
    inp.addEventListener("input", () => { press(null); move(i, +inp.value); });
    w.appendChild(inp); box.appendChild(w); inputs.push(inp); vals.push(w.querySelector("b"));
  });

  function move(i, v) {
    v = Math.min(B, Math.max(0, v));
    const others = alloc.reduce((a, x, j) => j === i ? a : a + x, 0), rest = B - v, n = alloc.length - 1;
    let next = alloc.map((x, j) => j === i ? v : (others > 0 ? x * rest / others : rest / n));
    next = next.map(x => Math.round(x / STEP) * STEP);
    const diff = B - next.reduce((a, b) => a + b, 0);
    if (diff !== 0) {
      let k = -1, best = -Infinity;
      next.forEach((x, j) => { if (j !== i && x + diff >= 0 && x > best) { best = x; k = j; } });
      next[k >= 0 ? k : i] += diff;
    }
    alloc = next; render();
  }

  const W = 600, H = 300, ml = 56, mr = 18, mt = 12, mb = 34;
  const ymax = Math.max(...S.map(s => prof(s, B))) * 1.08 || 1;
  const X = x => ml + x / B * (W - ml - mr), Y = y => mt + (1 - y / ymax) * (H - mt - mb);
  let svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Diminishing returns by segment">`;
  [0, .5, 1].forEach(t => {
    svg += `<line x1="${ml}" x2="${W - mr}" y1="${Y(t * ymax)}" y2="${Y(t * ymax)}" stroke="#E3DED6"/>`;
    svg += `<text x="${ml - 8}" y="${Y(t * ymax) + 4}" class="tick" text-anchor="end">${short(t * ymax)}</text>`;
  });
  [0, .25, .5, .75, 1].forEach(t => svg += `<text x="${X(t * B)}" y="${H - 10}" class="tick" text-anchor="${t === 1 ? "end" : "middle"}">${short(t * B)}</text>`);
  S.forEach((s, i) => {
    let d = ""; for (let k = 0; k <= 60; k++) { const x = B * k / 60; d += (k ? "L" : "M") + X(x).toFixed(1) + "," + Y(prof(s, x)).toFixed(1); }
    svg += `<path d="${d}" fill="none" stroke="${s.color}" stroke-width="3"/>`;
    svg += `<circle class="dotc" id="dot${i}" r="8" fill="${s.color}" stroke="#1C1726" stroke-width="2.5"/>`;
  });
  svg += `</svg>`;
  document.getElementById("curves").innerHTML = svg;

  function render() {
    inputs.forEach((inp, i) => {
      inp.value = alloc[i]; inp.style.setProperty("--p", (alloc[i] / B * 100) + "%");
      vals[i].textContent = money(alloc[i]);
      const dot = document.getElementById("dot" + i);
      dot.setAttribute("cx", X(alloc[i])); dot.setAttribute("cy", Y(prof(S[i], alloc[i])));
    });
    const p = total(alloc), d = p - ours;
    document.getElementById("r-profit").textContent = money(p);
    const del = document.getElementById("r-delta");
    del.textContent = Math.abs(d) < 1 ? "Same" : (d > 0 ? "+" : "−") + money(Math.abs(d));
    del.className = Math.abs(d) < 1 ? "" : (d > 0 ? "up" : "down");
  }
  press(names[0]); render();
})();
