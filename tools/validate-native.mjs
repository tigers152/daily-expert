// Run: node tools/validate-native.mjs            (check)
//      node tools/validate-native.mjs --update-baseline   (accept the current ids as the new floor)
// Checks the native app's bundled JSON in KnowItAll/KnowItAll/Content:
// schema, banned characters, bridge and checkpoint references, voice-line rules,
// and append-only id stability against tools/content-ids.baseline.json.
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const dir = join(root, "KnowItAll/KnowItAll/Content");
const baselinePath = join(root, "tools/content-ids.baseline.json");
const updateBaseline = process.argv.includes("--update-baseline");

const errors = [];
const warnings = [];
const err = (where, msg) => errors.push(`${where}: ${msg}`);
const warn = (where, msg) => warnings.push(`${where}: ${msg}`);

const load = (name) => {
  try {
    return JSON.parse(readFileSync(join(dir, name), "utf8"));
  } catch (e) {
    err(name, `cannot parse JSON (${e.message})`);
    return null;
  }
};

// Dashes: the user-facing copy rules ban em and en dashes everywhere, including accessibility text.
const DASH = /[—–]/;
function scanDashes(value, where) {
  if (typeof value === "string") {
    if (DASH.test(value)) err(where, `dash character in "${value.slice(0, 60)}"`);
  } else if (Array.isArray(value)) {
    value.forEach((v, i) => scanDashes(v, `${where}[${i}]`));
  } else if (value && typeof value === "object") {
    for (const [k, v] of Object.entries(value)) scanDashes(v, `${where}.${k}`);
  }
}

const isStr = (v) => typeof v === "string" && v.trim().length > 0;

function checkCard(card, where, seenQ, lessonId) {
  const kind = card.kind;
  if (!["concept", "mcq", "tf", "match", "order"].includes(kind)) {
    err(where, `unknown kind "${kind}"`);
    return;
  }
  if (kind === "concept") {
    if (!isStr(card.title)) err(where, "concept needs a title");
    if (!isStr(card.body)) err(where, "concept needs a body");
    if (card.source) {
      if (!isStr(card.source.label)) err(where, "source needs a label");
      if (!/^https:\/\//.test(card.source.url || "")) err(where, "source url must be https");
    } else if (card.tag !== "field") {
      warn(where, "concept has no source");
    }
    return;
  }
  if (!isStr(card.explain)) err(where, "question needs an explain");
  if (!isStr(card.objectiveId)) err(where, "question needs an objectiveId");
  if (!isStr(card.questionId)) {
    err(where, "question needs a questionId");
  } else {
    if (seenQ.has(card.questionId)) err(where, `duplicate questionId ${card.questionId}`);
    seenQ.add(card.questionId);
    if (lessonId && !card.questionId.startsWith(`${lessonId}.`)) {
      warn(where, `questionId ${card.questionId} does not start with ${lessonId}.`);
    }
  }
  if (kind === "mcq") {
    if (!isStr(card.prompt)) err(where, "mcq needs a prompt");
    const o = card.options;
    if (!Array.isArray(o) || o.length < 3 || o.length > 4 || !o.every(isStr)) err(where, "mcq needs 3 or 4 non-empty options");
    else {
      if (new Set(o).size !== o.length) err(where, "mcq has duplicate options");
      if (!Number.isInteger(card.answer) || card.answer < 0 || card.answer >= o.length) err(where, `mcq answer must be an index 0 to ${o.length - 1}`);
    }
  } else if (kind === "tf") {
    if (!isStr(card.statement)) err(where, "tf needs a statement");
    if (typeof card.answer !== "boolean") err(where, "tf answer must be true or false");
  } else if (kind === "match") {
    if (!isStr(card.prompt)) err(where, "match needs a prompt");
    const p = card.pairs;
    if (!Array.isArray(p) || p.length < 2 || p.length > 4 || !p.every((x) => Array.isArray(x) && x.length === 2 && x.every(isStr))) {
      err(where, "match needs 2 to 4 pairs of 2 strings");
    } else {
      if (new Set(p.map((x) => x[0])).size !== p.length) err(where, "match has duplicate left items");
      if (new Set(p.map((x) => x[1])).size !== p.length) err(where, "match has duplicate right items");
      if (p.length < 3) warn(where, "match with fewer than 3 pairs is too easy");
    }
  } else if (kind === "order") {
    if (!isStr(card.prompt)) err(where, "order needs a prompt");
    const it = card.items;
    if (!Array.isArray(it) || it.length < 3 || it.length > 6 || !it.every(isStr)) err(where, "order needs 3 to 6 non-empty items");
    else if (new Set(it).size !== it.length) err(where, "order has duplicate items");
  }
}

// ---------- territories ----------
const territories = {};
const lessonIds = new Set();
const questionIdsByLesson = {};
const baselineNow = { territories: {} };

for (const name of ["grid", "energy", "history", "discovery"]) {
  const t = load(`${name}.json`);
  if (!t) continue;
  territories[name] = t;
  scanDashes(t, name);
  for (const f of ["id", "name", "icon"]) if (!isStr(t[f])) err(name, `territory missing ${f}`);
  if (t.id !== name) err(name, `territory id "${t.id}" should match file name`);
  if (!Array.isArray(t.units) || !t.units.length) {
    err(name, "territory has no units");
    continue;
  }
  const unitIds = new Set();
  const order = [];
  for (const u of t.units) {
    const uw = `${name}/${u.id}`;
    if (unitIds.has(u.id)) err(uw, "duplicate unit id");
    unitIds.add(u.id);
    for (const f of ["id", "title", "blurb"]) if (!isStr(u[f])) err(uw, `unit missing ${f}`);
    if (!Array.isArray(u.lessons) || !u.lessons.length) err(uw, "unit has no lessons");
    for (const l of u.lessons || []) {
      const lw = `${name}/${l.id}`;
      if (lessonIds.has(l.id)) err(lw, "duplicate lesson id across territories");
      lessonIds.add(l.id);
      order.push(l.id);
      for (const f of ["id", "title", "icon", "hook", "outro"]) if (!isStr(l[f])) err(lw, `lesson missing ${f}`);
      if (!Array.isArray(l.cards) || !l.cards.length) {
        err(lw, "lesson has no cards");
        continue;
      }
      const seenQ = new Set();
      l.cards.forEach((c, i) => checkCard(c, `${lw}.cards[${i}]`, seenQ, l.id));
      (l.review || []).forEach((c, i) => checkCard(c, `${lw}.review[${i}]`, seenQ, l.id));
      (l.supplementalReview || []).forEach((c, i) => checkCard(c, `${lw}.supplementalReview[${i}]`, seenQ, l.id));
      const qs = l.cards.filter((c) => c.kind !== "concept").length;
      if (qs === 0) warn(lw, "lesson has no questions");
      if (!(l.review || []).length) warn(lw, "lesson has no review questions");
      questionIdsByLesson[l.id] = [...seenQ];
    }
  }
  const campaigns = t.campaigns || [];
  for (const c of campaigns) {
    if (!isStr(c.id) || !isStr(c.title)) err(`${name}/campaign`, "campaign needs id and title");
    for (const id of c.lessons || []) {
      // Stops that are not installed yet are allowed to show as forthcoming.
      if (!order.includes(id)) warn(`${name}/campaign ${c.id}`, `lesson ${id} is not installed yet`);
    }
  }
  baselineNow.territories[name] = {
    lessons: order,
    questions: Object.fromEntries(order.map((id) => [id, questionIdsByLesson[id] || []])),
  };
}

// ---------- checkpoints ----------
const checkpoints = load("checkpoints.json");
if (checkpoints) {
  scanDashes(checkpoints, "checkpoints");
  const seenCp = new Set();
  const seenAfter = new Set();
  const seenQ = new Set();
  for (const cp of checkpoints) {
    const w = `checkpoints/${cp.id}`;
    if (seenCp.has(cp.id)) err(w, "duplicate checkpoint id");
    seenCp.add(cp.id);
    for (const f of ["id", "territory", "afterUnit", "landmark", "title", "icon", "hook", "outro"]) {
      if (!isStr(cp[f])) err(w, `checkpoint missing ${f}`);
    }
    const t = territories[cp.territory];
    if (!t) err(w, `unknown territory ${cp.territory}`);
    else {
      if (!t.units.some((u) => u.id === cp.afterUnit)) err(w, `afterUnit ${cp.afterUnit} not found in ${cp.territory}`);
      const key = `${cp.territory}/${cp.afterUnit}`;
      if (seenAfter.has(key)) err(w, `second checkpoint after ${key}`);
      seenAfter.add(key);
    }
    if (!Array.isArray(cp.requires) || !cp.requires.length) err(w, "checkpoint needs requires");
    for (const id of cp.requires || []) if (!lessonIds.has(id)) err(w, `requires unknown lesson ${id}`);
    const cards = cp.cards || [];
    const questions = cards.filter((c) => c.kind !== "concept").length;
    if (questions !== 3) warn(w, `has ${questions} scored questions, the engine scores 3`);
    cards.forEach((c, i) => checkCard(c, `${w}.cards[${i}]`, seenQ, cp.id));
  }
}

// ---------- bridges ----------
const bridges = load("bridges.json");
if (bridges) {
  scanDashes(bridges, "bridges");
  const seen = new Set();
  for (const [i, b] of bridges.entries()) {
    const w = `bridges[${i}]`;
    if (!lessonIds.has(b.from)) err(w, `from lesson ${b.from} not found`);
    if (!lessonIds.has(b.to)) err(w, `to lesson ${b.to} not found`);
    if (!isStr(b.line)) err(w, "bridge needs a line");
    else if (b.line.length > 260) warn(w, `line is ${b.line.length} characters, keep it to a short speech bubble`);
    const key = `${b.from}>${b.to}`;
    if (seen.has(key)) err(w, `duplicate bridge ${key}`);
    seen.add(key);
  }
}

// ---------- Atlas voice ----------
// Keep in step with `enum Situation` in Engine/AtlasVoice.swift.
const SITUATIONS = [
  "correct_identify", "correct_evidence", "correct_quantity", "correct_relation",
  "combo_three", "combo_five", "combo_eight",
  "miss_close", "miss_units", "miss_sequence", "miss_scope", "miss_again",
  "repaired", "comeback", "shield_used", "daily_goal", "heavy_preview", "heavy_earned",
  "rank_up", "tier_up", "artifact_found", "morning", "midday", "evening",
  "bridge_open", "due_review_start", "region_relit", "boss_arrival", "boss_clear", "content_end", "checkpoint_retry",
];
const voice = load("atlas_voice.json");
if (voice) {
  scanDashes(voice, "atlas_voice");
  const seen = new Set();
  const sentences = (s) => (s.match(/[.!?](\s|$)/g) || []).length || 1;
  for (const [name, sit] of Object.entries(voice.situations || {})) {
    if (!SITUATIONS.includes(name)) warn(`voice/${name}`, "situation is not in the Swift enum");
    if (!Array.isArray(sit.lines) || !sit.lines.length) err(`voice/${name}`, "no lines");
    for (const line of sit.lines || []) {
      const w = `voice/${name}/${line.id}`;
      if (!isStr(line.id) || !isStr(line.text)) {
        err(w, "line needs id and text");
        continue;
      }
      if (seen.has(line.id)) err(w, "duplicate line id");
      seen.add(line.id);
      if (sentences(line.text) > 2) err(w, `more than 2 sentences: "${line.text}"`);
      if (line.text.length > 140) warn(w, `${line.text.length} characters, too long for the bubble`);
    }
    if ((sit.lines || []).length < 6) warn(`voice/${name}`, `only ${(sit.lines || []).length} lines, repeats show up fast`);
  }
  for (const s of SITUATIONS) {
    if (!voice.situations?.[s]) warn("voice", `no lines for situation ${s}, Atlas will stay silent there`);
  }
  const topicIds = new Set();
  for (const [i, d] of (voice.discoveryTopics || []).entries()) {
    const w = `voice/discoveryTopics[${i}]`;
    for (const f of ["id", "title", "interest", "hook"]) if (!isStr(d[f])) err(w, `topic missing ${f}`);
    if (topicIds.has(d.id)) err(w, `duplicate topic id ${d.id}`);
    topicIds.add(d.id);
  }
}

// ---------- append-only id stability ----------
if (updateBaseline) {
  writeFileSync(baselinePath, JSON.stringify(baselineNow, null, 1) + "\n");
  console.log(`Baseline written to tools/content-ids.baseline.json`);
} else if (existsSync(baselinePath)) {
  const base = JSON.parse(readFileSync(baselinePath, "utf8"));
  for (const [tname, b] of Object.entries(base.territories)) {
    const now = baselineNow.territories[tname];
    if (!now) {
      err(`baseline/${tname}`, "territory missing");
      continue;
    }
    b.lessons.forEach((id, i) => {
      if (now.lessons[i] !== id) err(`baseline/${tname}`, `lesson order changed at position ${i + 1}: was ${id}, now ${now.lessons[i] ?? "missing"}. Progress keys on lesson ids, so append new lessons at the end`);
    });
    for (const [lid, qs] of Object.entries(b.questions)) {
      const nowQs = now.questions[lid] || [];
      for (const q of qs) if (!nowQs.includes(q)) err(`baseline/${lid}`, `questionId ${q} disappeared. Mastery history keys on it`);
    }
  }
} else {
  warn("baseline", "tools/content-ids.baseline.json is missing, run with --update-baseline");
}

const lessonCount = Object.values(territories).reduce((n, t) => n + t.units.reduce((m, u) => m + u.lessons.length, 0), 0);
console.log(`Checked ${Object.keys(territories).length} territories, ${lessonCount} lessons.`);
for (const w of warnings) console.log(`warning  ${w}`);
for (const e of errors) console.log(`error    ${e}`);
console.log(`${errors.length} error(s), ${warnings.length} warning(s)`);
process.exit(errors.length ? 1 : 0);
