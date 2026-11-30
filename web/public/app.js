// Rounds Review: the Chrome companion to Rounds by StatLab.
// Every AI call goes through Firebase AI Logic hybrid inference: Gemini Nano
// in Chrome when it is available, Gemini in the cloud otherwise. The badge on
// each answer comes from the SDK's own `response.inferenceSource`.

import { initializeApp } from "https://www.gstatic.com/firebasejs/13.4.0/firebase-app.js";
import {
  initializeAppCheck,
  ReCaptchaEnterpriseProvider,
} from "https://www.gstatic.com/firebasejs/13.4.0/firebase-app-check.js";
import {
  getAI,
  getGenerativeModel,
  GoogleAIBackend,
  InferenceMode,
  InferenceSource,
} from "https://www.gstatic.com/firebasejs/13.4.0/firebase-ai.js";
import { firebaseConfig, recaptchaEnterpriseSiteKey } from "./firebase-config.js";
import {
  parseSharedRound,
  usesOnlyKnownNumbers,
  debriefPrompt,
  askPrompt,
  SAMPLE_ROUND,
} from "./round.js";

const CLOUD_MODEL = "gemini-3.5-flash-lite";
// Gemini Nano in Chrome: English text in, English text out.
const NANO_OPTIONS = {
  expectedInputs: [{ type: "text", languages: ["en"] }],
  expectedOutputs: [{ type: "text", languages: ["en"] }],
};

const app = initializeApp(firebaseConfig);

// Firebase AI Logic requires App Check: every request carries a
// reCAPTCHA Enterprise attestation for this web app.
if (recaptchaEnterpriseSiteKey) {
  initializeAppCheck(app, {
    provider: new ReCaptchaEnterpriseProvider(recaptchaEnterpriseSiteKey),
    isTokenAutoRefreshEnabled: true,
  });
}

const ai = getAI(app, { backend: new GoogleAIBackend() });

const MODES = {
  prefer_on_device: { mode: InferenceMode.PREFER_ON_DEVICE, label: "Prefer on-device" },
  only_on_device: { mode: InferenceMode.ONLY_ON_DEVICE, label: "Only on-device" },
  prefer_in_cloud: { mode: InferenceMode.PREFER_IN_CLOUD, label: "Prefer cloud" },
  only_in_cloud: { mode: InferenceMode.ONLY_IN_CLOUD, label: "Only cloud" },
};
const models = {};
function modelFor(key) {
  models[key] ??= getGenerativeModel(ai, {
    mode: MODES[key].mode,
    inCloudParams: { model: CLOUD_MODEL },
    onDeviceParams: { createOptions: NANO_OPTIONS },
  });
  return models[key];
}

// ---------- DOM ----------
const $ = (id) => document.getElementById(id);
const els = {
  nano: $("nano-status"),
  input: $("round-input"),
  load: $("load-sample"),
  open: $("open-round"),
  inputError: $("input-error"),
  intro: $("intro"),
  newRound: $("new-round"),
  roundCaption: $("round-caption"),
  roundSection: $("round"),
  course: $("course"),
  tiles: $("tiles"),
  holes: $("holes"),
  modes: $("modes"),
  debrief: $("write-debrief"),
  askForm: $("ask-form"),
  question: $("question"),
  answers: $("answers"),
  onDeviceCount: $("count-device"),
  cloudCount: $("count-cloud"),
  avgDevice: $("avg-device"),
  avgCloud: $("avg-cloud"),
  privacy: $("privacy"),
};

let round = null;
const tally = { [InferenceSource.ON_DEVICE]: [], [InferenceSource.IN_CLOUD]: [] };

// ---------- Gemini Nano status (Chrome's Prompt API) ----------
async function refreshNanoStatus(note) {
  let state = "unavailable";
  try {
    if (typeof LanguageModel !== "undefined") state = await LanguageModel.availability(NANO_OPTIONS);
  } catch {
    state = "unavailable";
  }
  const text = {
    available: "Gemini Nano ready in this browser",
    downloadable: "Gemini Nano can be downloaded",
    downloading: "Gemini Nano downloading",
    unavailable: "No on-device model here: answers use the cloud",
  }[state] || `Gemini Nano: ${state}`;
  els.nano.textContent = note ? `${text} · ${note}` : text;
  els.nano.dataset.state = state;
  return state;
}

let deviceInitStarted = false;
function initDeviceModelOnGesture() {
  // Firebase AI Logic: initializeDeviceModel() must run on a user gesture.
  if (deviceInitStarted) return;
  deviceInitStarted = true;
  const model = modelFor("prefer_on_device");
  model
    .initializeDeviceModel?.((progress) => {
      refreshNanoStatus(`${Math.round(progress * 100)}%`);
    })
    ?.then(() => refreshNanoStatus())
    .catch(() => refreshNanoStatus());
}

// ---------- Round ----------
function showRound(text) {
  els.inputError.hidden = true;
  try {
    round = parseSharedRound(text);
  } catch (err) {
    els.inputError.textContent = err.message;
    els.inputError.hidden = false;
    return;
  }
  const s = round.stats;
  els.course.textContent = round.course;
  els.roundCaption.textContent = `Round summary · ${s.holesPlayed} holes`;
  els.tiles.replaceChildren(
    stat("Score", s.strokes ?? "–", s.toPar),
    stat("Fairways", s.fairways ? `${s.fairways.hit}/${s.fairways.of}` : "–"),
    stat("Greens", s.greens ? `${s.greens.hit}/${s.greens.of}` : "–"),
    stat("Putts", s.putts ?? "–"),
  );
  els.holes.replaceChildren(
    ...round.holes.map((h) => {
      const tr = document.createElement("tr");
      const diff = h.strokes - h.par;
      const putts = h.shots.filter((x) => x.startsWith("Putter")).length;
      const misses = h.shots
        .filter((x) => !x.startsWith("Putter"))
        .flatMap((x) => x.split(" · ").filter((part) => ["left", "right", "short", "long"].includes(part)));
      for (const [text, cls] of [
        [h.number], [h.par], [h.strokes, diff < 0 ? "under" : diff > 0 ? "over" : ""], [putts], [misses.join(", ") || "—"],
      ]) {
        const td = document.createElement("td");
        td.textContent = text;
        if (cls) td.className = cls;
        tr.append(td);
      }
      return tr;
    }),
  );
  els.answers.replaceChildren();
  els.intro.hidden = true;
  els.roundSection.hidden = false;
  window.scrollTo({ top: 0, behavior: "smooth" });
}

function stat(label, value, toPar) {
  const div = document.createElement("div");
  div.className = "stat";
  div.innerHTML = `<div class="stat-label"></div><div class="stat-value"></div>`;
  div.querySelector(".stat-label").textContent = label;
  const v = div.querySelector(".stat-value");
  v.textContent = String(value);
  if (toPar) {
    const span = document.createElement("span");
    span.className = toPar.startsWith("+") ? "over" : toPar === "even" ? "even" : "under";
    span.textContent = ` ${toPar}`;
    v.append(span);
  }
  return div;
}

// ---------- AI calls ----------
function selectedMode() {
  return els.modes.querySelector("input:checked").value;
}

async function runHybrid(title, prompt, guardSources) {
  const modeKey = selectedMode();
  const card = answerCard(title, MODES[modeKey].label);
  const started = performance.now();
  try {
    const result = await modelFor(modeKey).generateContent(prompt);
    const ms = Math.round(performance.now() - started);
    const source = result.response.inferenceSource ?? InferenceSource.IN_CLOUD;
    const text = result.response.text().trim();
    tally[source].push(ms);
    updateScoreboard();
    const ok = usesOnlyKnownNumbers(text, ...guardSources);
    card.finish({ source, ms, text, ok });
  } catch (err) {
    card.fail(err);
  }
}

function answerCard(title, modeLabel) {
  const article = document.createElement("article");
  article.className = "answer pending";
  article.innerHTML = `
    <header><h3></h3><span class="pill">Thinking…</span></header>
    <p class="answer-text"></p>
    <footer class="meta"></footer>`;
  article.querySelector("h3").textContent = title;
  article.querySelector(".meta").textContent = modeLabel;
  els.answers.prepend(article);

  return {
    finish({ source, ms, text, ok }) {
      const onDevice = source === InferenceSource.ON_DEVICE;
      article.className = `answer ${onDevice ? "on-device" : "cloud"}`;
      const badge = article.querySelector(".pill");
      badge.className = `pill ${onDevice ? "device" : "cloud"}`;
      badge.textContent = onDevice ? "On-device" : "Cloud";
      article.querySelector(".meta").textContent = [
        onDevice ? "Gemini Nano in Chrome" : `Gemini (${CLOUD_MODEL})`,
        `${ms} ms`,
        modeLabel,
        `inferenceSource: ${source}`,
      ].join(" · ");
      const p = article.querySelector(".answer-text");
      if (ok) {
        p.textContent = text;
      } else {
        article.classList.add("rejected");
        p.textContent =
          "The model used a number the app didn't compute, so its answer was discarded. The stats above are the facts. Try again.";
      }
    },
    fail(err) {
      article.className = "answer failed";
      article.querySelector(".pill").className = "pill failed";
      article.querySelector(".pill").textContent = "No answer";
      article.querySelector(".answer-text").textContent = friendlyError(err);
    },
  };
}

function friendlyError(err) {
  const msg = String(err?.message || err);
  if (/ONLY_ON_DEVICE|on-device model is not available|LanguageModel API not available/i.test(msg)) {
    return "Only on-device was chosen, and Gemini Nano isn't available in this browser. Pick Prefer on-device to fall back to the cloud.";
  }
  if (/app.?check/i.test(msg)) return "App Check rejected this request. (" + msg + ")";
  return msg;
}

function updateScoreboard() {
  const d = tally[InferenceSource.ON_DEVICE];
  const c = tally[InferenceSource.IN_CLOUD];
  const avg = (xs) => (xs.length ? ` · ${(xs.reduce((a, b) => a + b, 0) / xs.length / 1000).toFixed(1)} s` : "");
  const count = (n) => `${n} answer${n === 1 ? "" : "s"}`;
  els.onDeviceCount.textContent = count(d.length);
  els.cloudCount.textContent = count(c.length);
  els.avgDevice.textContent = avg(d);
  els.avgCloud.textContent = avg(c);
  els.privacy.textContent = c.length
    ? `${d.length} of ${d.length + c.length} answers never left this computer.`
    : d.length
      ? "Every answer so far ran on this computer. Your round never left the browser."
      : "";
}

// ---------- Wiring ----------
els.load.addEventListener("click", () => {
  initDeviceModelOnGesture();
  els.input.value = SAMPLE_ROUND;
  showRound(SAMPLE_ROUND);
});
els.newRound.addEventListener("click", () => {
  els.roundSection.hidden = true;
  els.intro.hidden = false;
  els.input.focus();
});
els.open.addEventListener("click", () => {
  initDeviceModelOnGesture();
  showRound(els.input.value);
});
els.debrief.addEventListener("click", () => {
  initDeviceModelOnGesture();
  if (round) runHybrid("Debrief", debriefPrompt(round.facts), [round.facts]);
});
els.askForm.addEventListener("submit", (e) => {
  e.preventDefault();
  initDeviceModelOnGesture();
  const q = els.question.value.trim();
  if (!round || !q) return;
  runHybrid(q, askPrompt(round.facts, q), [round.facts, q]);
});
document.querySelectorAll("[data-question]").forEach((b) =>
  b.addEventListener("click", () => {
    els.question.value = b.dataset.question;
    els.askForm.requestSubmit();
  }),
);

refreshNanoStatus();
