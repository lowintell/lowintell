.pragma library
// Colour maths + palette presets. A "palette" is a plain object of hex strings:
//   bg bgDeep surface surfaceHi overlay border text textDim muted
//   accent onAccent accentSoft onAccentSoft secondary tertiary urgent warn ok
//   term: [16 ANSI colours]

// ---------- hex / hsl helpers ----------
function clamp(x, a, b) { return Math.max(a, Math.min(b, x)); }

function hexToRgb(h) {
    h = String(h).replace("#", "");
    if (h.length === 8) h = h.slice(2); // drop #AARRGGBB alpha
    if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];   // #f80 -> #ff8800
    return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)];
}
function rgbToHex(r, g, b) {
    const f = v => clamp(Math.round(v), 0, 255).toString(16).padStart(2, "0");
    return "#" + f(r) + f(g) + f(b);
}
function hexToHsl(hex) {
    let [r, g, b] = hexToRgb(hex).map(v => v / 255);
    const max = Math.max(r, g, b), min = Math.min(r, g, b);
    let h = 0, s = 0;
    const l = (max + min) / 2;
    if (max !== min) {
        const d = max - min;
        s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
        if (max === r) h = (g - b) / d + (g < b ? 6 : 0);
        else if (max === g) h = (b - r) / d + 2;
        else h = (r - g) / d + 4;
        h *= 60;
    }
    return [h, s, l];
}
function hslToHex(h, s, l) {
    h = ((h % 360) + 360) % 360; s = clamp(s, 0, 1); l = clamp(l, 0, 1);
    const c = (1 - Math.abs(2 * l - 1)) * s, x = c * (1 - Math.abs((h / 60) % 2 - 1)), m = l - c / 2;
    let r = 0, g = 0, b = 0;
    if (h < 60) [r, g, b] = [c, x, 0];
    else if (h < 120) [r, g, b] = [x, c, 0];
    else if (h < 180) [r, g, b] = [0, c, x];
    else if (h < 240) [r, g, b] = [0, x, c];
    else if (h < 300) [r, g, b] = [x, 0, c];
    else [r, g, b] = [c, 0, x];
    return rgbToHex((r + m) * 255, (g + m) * 255, (b + m) * 255);
}
function mix(a, b, t) {
    const x = hexToRgb(a), y = hexToRgb(b);
    return rgbToHex(x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t);
}
function strip(hex) { return String(hex).replace("#", "").slice(-6); }

// ---------- ANSI colours from a palette ----------
// Fixed hues pulled 15% toward the accent hue, so terminals feel related to the theme
// while red still looks red.
function terminal(p) {
    const [ah, as] = hexToHsl(p.accent);
    const sat = clamp(as * 0.85, 0.22, 0.55);
    const bend = h => { let d = ((ah - h + 540) % 360) - 180; return h + d * 0.15; };
    const hue = { red: 350, green: 140, yellow: 42, blue: 222, magenta: 285, cyan: 188 };
    const n = h => hslToHex(bend(h), sat, 0.64);
    const b = h => hslToHex(bend(h), sat * 0.9, 0.76);
    return [
        p.bgDeep, n(hue.red), n(hue.green), n(hue.yellow), n(hue.blue), n(hue.magenta), n(hue.cyan), p.textDim,
        p.border, b(hue.red), b(hue.green), b(hue.yellow), b(hue.blue), b(hue.magenta), b(hue.cyan), p.text
    ];
}

function luminance(hex) {
    const c = hexToRgb(hex).map(v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

// Fill in anything a palette is missing. Only bg, text and accent are required,
// so a hand-made preset can be just those three colours.
function complete(p) {
    const o = Object.assign({}, p);
    o.bg = o.bg || "#15151f";
    o.text = o.text || "#d6d9e6";
    o.accent = o.accent || "#8891b5";
    o.bgDeep = o.bgDeep || mix(o.bg, "#000000", 0.4);
    o.surface = o.surface || mix(o.bg, o.text, 0.05);
    o.surfaceHi = o.surfaceHi || mix(o.surface, o.text, 0.08);
    o.overlay = o.overlay || mix(o.surface, o.text, 0.15);
    o.border = o.border || mix(o.bg, o.text, 0.25);
    o.textDim = o.textDim || mix(o.text, o.bg, 0.35);
    o.muted = o.muted || mix(o.textDim, o.bg, 0.35);
    o.secondary = o.secondary || mix(o.accent, o.text, 0.3);
    o.tertiary = o.tertiary || hslToHex(hexToHsl(o.accent)[0] + 40, hexToHsl(o.accent)[1], hexToHsl(o.accent)[2]);
    o.urgent = o.urgent || "#c97b8f";
    o.accentSoft = o.accentSoft || mix(o.accent, o.bg, 0.65);
    o.onAccent = o.onAccent || (luminance(o.accent) > 0.3 ? o.bgDeep : "#ffffff");
    o.onAccentSoft = o.onAccentSoft || o.text;
    o.warn = o.warn || hslToHex(42, 0.45, 0.66);
    o.ok = o.ok || hslToHex(145, 0.3, 0.62);
    if (!o.term || o.term.length !== 16) o.term = terminal(o);
    return o;
}

// ---------- keep the theme as colourful as the colour it came from ----------
// Material schemes keep only the hue of the source and give it a fixed colourfulness,
// so a greyish wallpaper colour turns into a clearly green/blue theme. This scales the
// palette's saturation by how colourful the source really is: grey in, grey out
// (with a hint of its tint); colourful sources are left alone.
function chroma(hex) {
    const c = hexToRgb(hex).map(v => v / 255);
    return Math.max(c[0], c[1], c[2]) - Math.min(c[0], c[1], c[2]);
}
function tameToSource(p, sourceHex) {
    if (!/^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(String(sourceHex || ""))) return p;   // no usable source: leave as is
    const f = clamp(chroma(sourceHex) / 0.22, 0, 1);   // full colour from ~22% chroma upward
    if (f >= 1) return p;
    const o = {};
    const keep = { urgent: 1, warn: 1, ok: 1 };        // red/yellow/green signals stay readable
    for (const k in p) {
        if (k === "term") continue;                     // re-derived from the new accent
        const v = p[k];
        if (keep[k] || typeof v !== "string" || v[0] !== "#") { o[k] = v; continue; }
        const hsl = hexToHsl(v);
        o[k] = hslToHex(hsl[0], hsl[1] * f, hsl[2]);
    }
    return complete(o);
}

// ---------- preset .txt files (~/.config/quickshell/savedpresetcolors) ----------
// "key = #rrggbb" per line, '#' comments allowed. Friendly key names:
const textKeys = {
    background: "bg", surface: "surface", text: "text", accent: "accent",
    secondary: "secondary", tertiary: "tertiary", urgent: "urgent",
    // optional extras for fine-tuning
    deep: "bgDeep", raised: "surfaceHi", overlay: "overlay", border: "border",
    dim: "textDim", muted: "muted", accentsoft: "accentSoft", onaccent: "onAccent",
    warn: "warn", ok: "ok"
};
// the colours the editor shows, in order
const editorKeys = [
    { key: "background", label: "Background" },
    { key: "surface", label: "Surface" },
    { key: "text", label: "Text" },
    { key: "accent", label: "Accent" },
    { key: "secondary", label: "Secondary" },
    { key: "tertiary", label: "Tertiary" },
    { key: "urgent", label: "Urgent" }
];

function fromText(txt) {
    const p = {}, term = [];
    let name = "";
    String(txt).split("\n").forEach(line => {
        const m = line.match(/^\s*([A-Za-z0-9_]+)\s*[=:]\s*(.+?)\s*$/);
        if (!m) return;   // comments and blank lines never match
        const k = m[1].toLowerCase(), v = m[2];
        if (k === "name") { name = v; return; }
        let hex = (v.match(/#?([0-9a-fA-F]{6})\b/) || [])[1];
        if (!hex) {   // short form #rgb
            const sh = (v.match(/#([0-9a-fA-F]{3})\b/) || [])[1];
            if (sh) hex = sh[0] + sh[0] + sh[1] + sh[1] + sh[2] + sh[2];
        }
        if (!hex) return;
        const tm = k.match(/^color(\d{1,2})$/);
        if (tm && +tm[1] < 16) term[+tm[1]] = "#" + hex.toLowerCase();
        else if (textKeys[k]) p[textKeys[k]] = "#" + hex.toLowerCase();
    });
    if (!p.bg || !p.text || !p.accent) return null;
    if (term.filter(x => x).length === 16) p.term = term;
    return { name: name, palette: complete(p) };
}

function toText(name, colors) {
    let s = "# Tide preset colors. Edit by hand if you like: the shell reloads it when saved.\n" +
            "# Only background, text and accent are required; the rest is worked out from them.\n" +
            "name = " + name + "\n";
    editorKeys.forEach(e => { if (colors[e.key]) s += e.key + " = " + colors[e.key] + "\n"; });
    return s;
}

// palette -> the editor's friendly keys
function toEditor(p) {
    const out = {};
    for (const k in textKeys) if (editorKeys.some(e => e.key === k)) out[k] = p[textKeys[k]];
    return out;
}

// ---------- dominant colours of an image ----------
// pixels: array of [r,g,b]. Small k-means; returns up to `k` hex colours, ranked so
// common AND colourful clusters come first (plain black/grey ones sink, but stay available).
function dominant(pixels, k) {
    if (!pixels.length) return [];
    const dist = (a, b) => (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2;
    // k-means++ style seeding, deterministic: start at the mean, then farthest points
    const mean = [0, 0, 0];
    pixels.forEach(p => { mean[0] += p[0]; mean[1] += p[1]; mean[2] += p[2]; });
    let cents = [mean.map(v => v / pixels.length)];
    while (cents.length < k) {
        let best = null, bd = -1;
        for (const p of pixels) {
            const d = Math.min(...cents.map(c => dist(p, c)));
            if (d > bd) { bd = d; best = p; }
        }
        cents.push(best.slice());
    }
    let counts = [];
    for (let it = 0; it < 10; it++) {
        const sums = cents.map(() => [0, 0, 0]);
        counts = cents.map(() => 0);
        for (const p of pixels) {
            let bi = 0, bd = Infinity;
            for (let i = 0; i < cents.length; i++) { const d = dist(p, cents[i]); if (d < bd) { bd = d; bi = i; } }
            sums[bi][0] += p[0]; sums[bi][1] += p[1]; sums[bi][2] += p[2]; counts[bi]++;
        }
        cents = cents.map((c, i) => counts[i] ? sums[i].map(v => v / counts[i]) : c);
    }
    const out = cents.map((c, i) => {
        const hex = rgbToHex(c[0], c[1], c[2]);
        const [, s, l] = hexToHsl(hex);
        const chroma = s * (1 - Math.abs(2 * l - 1));
        return { hex: hex, score: counts[i] / pixels.length * (0.15 + chroma * 3) * (l < 0.08 ? 0.3 : 1), n: counts[i] };
    }).filter(x => x.n > 0);
    out.sort((a, b) => b.score - a.score);
    // drop near-duplicates
    const keep = [];
    out.forEach(x => { if (!keep.some(y => dist(hexToRgb(x.hex), hexToRgb(y)) < 400)) keep.push(x.hex); });
    return keep;
}

// ---------- matugen (Material You) -> palette ----------
function fromMatugen(json) {
    const c = json.colors || {};
    const g = (k, fb) => {
        const v = c[k];
        if (!v) return fb;
        const d = v.dark !== undefined ? v.dark : v.default;
        return typeof d === "string" ? d : (d && d.color) || fb;
    };
    return complete({
        bg: g("surface"),
        bgDeep: g("surface_container_lowest"),
        surface: g("surface_container"),
        surfaceHi: g("surface_container_high"),
        overlay: g("surface_container_highest"),
        border: g("outline_variant"),
        text: g("on_surface"),
        textDim: g("on_surface_variant"),
        muted: g("outline"),
        accent: g("primary"),
        onAccent: g("on_primary"),
        accentSoft: g("primary_container"),
        onAccentSoft: g("on_primary_container"),
        secondary: g("secondary"),
        tertiary: g("tertiary"),
        urgent: g("error"),
    });
}

// ---------- presets ----------
const presets = {
    // The user's own palette: dusk seascape, slate clouds and a lavender horizon.
    "Slate Tide": {
        bg: "#15151f", bgDeep: "#0a0a0f", surface: "#1c1c28", surfaceHi: "#2a2d3e", overlay: "#363a52",
        border: "#46495e", text: "#d6d9e6", textDim: "#8b8fa3", muted: "#696b86",
        accent: "#8891b5", onAccent: "#0a0a0f", accentSoft: "#363a52", onAccentSoft: "#d6d9e6",
        secondary: "#7f9bab", tertiary: "#b2addd", urgent: "#c97b8f", warn: "#cbb584", ok: "#8eae9d",
        term: ["#0a0a0f", "#c97b8f", "#8eae9d", "#cbb584", "#7a84b0", "#b2addd", "#7f9bab", "#c3c4d6",
               "#46495e", "#dba0ae", "#a9c7b7", "#ddcba3", "#9aa3c9", "#c9c5ea", "#a0b9c6", "#dedfef"]
    },
    "Dusk Coast": {
        bg: "#191a28", bgDeep: "#0e0e17", surface: "#20212f", surfaceHi: "#282a3c", overlay: "#383b52",
        border: "#484c68", text: "#c3c4d6", textDim: "#9a9bb3", muted: "#696b86",
        accent: "#a3a7d9", onAccent: "#0e0e17", accentSoft: "#383b52", onAccentSoft: "#dedfef",
        secondary: "#9aa3c9", tertiary: "#7e9b97", urgent: "#c97b8f", warn: "#cbb584", ok: "#8eae9d"
    },
    "Driftwood": {
        bg: "#1b1714", bgDeep: "#110e0c", surface: "#241f1b", surfaceHi: "#2f2924", overlay: "#3d352e",
        border: "#54493f", text: "#e8ddd0", textDim: "#a89a8b", muted: "#7d7064",
        accent: "#d4a373", onAccent: "#1b1714", accentSoft: "#4a3a2b", onAccentSoft: "#f1e3d3",
        secondary: "#a7b48a", tertiary: "#c98a7d", urgent: "#d9776b", warn: "#e0b86b", ok: "#a7b48a"
    },
    "Kelp": {
        bg: "#101714", bgDeep: "#0a0f0d", surface: "#16201c", surfaceHi: "#1e2a25", overlay: "#29372f",
        border: "#3a4c43", text: "#dbe8e0", textDim: "#91a89b", muted: "#6b8276",
        accent: "#7fc8a9", onAccent: "#0a0f0d", accentSoft: "#234235", onAccentSoft: "#d7f2e6",
        secondary: "#8fb3c9", tertiary: "#c9b98f", urgent: "#d98080", warn: "#d9c27f", ok: "#7fc8a9"
    }
};
const presetNames = Object.keys(presets);

function preset(name) { return complete(presets[name] || presets["Slate Tide"]); }
