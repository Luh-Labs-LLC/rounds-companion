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
  unexpectedNumbers,
  encodeRoundHash,
  decodeRoundHash,
  clubDistancesFromHoles,
  suggestClub,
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
  toggleShots: $("toggle-shots"),
  copyLink: $("copy-link"),
  clubsCard: $("clubs-card"),
  targetYards: $("target-yards"),
  clubPick: $("club-pick"),
  clubList: $("club-list"),
  phoneDebriefCard: $("phone-debrief-card"),
  phoneDebrief: $("phone-debrief"),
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
let roundText = "";
let clubBook = [];
let showAllShots = false;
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
  roundText = text;
  showAllShots = false;
  els.toggleShots.textContent = "Show shots";
  els.copyLink.textContent = "Copy share link";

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
    ...round.holes.flatMap((h) => {
      const tr = document.createElement("tr");
      tr.className = "hole-row";
      tr.tabIndex = 0;
      tr.setAttribute("aria-expanded", "false");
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

      const detail = document.createElement("tr");
      detail.className = "shot-detail";
      detail.hidden = true;
      const detailTd = document.createElement("td");
      detailTd.colSpan = 5;
      const list = document.createElement("div");
      list.className = "shot-list";
      if (h.shots.length) {
        h.shots.forEach((shot, index) => {
          const item = document.createElement("div");
          item.className = "shot-item";
          const num = document.createElement("span");
          num.className = "shot-num";
          num.textContent = `${index + 1}.`;
          const desc = document.createElement("span");
          desc.textContent = shot;
          item.append(num, desc);
          list.append(item);
        });
      } else {
        list.textContent = "No shot breakdown recorded for this hole.";
      }
      detailTd.append(list);
      detail.append(detailTd);

      const toggle = () => {
        const open = detail.hidden;
        detail.hidden = !open;
        tr.setAttribute("aria-expanded", String(open));
      };
      tr.addEventListener("click", toggle);
      tr.addEventListener("keydown", (e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          toggle();
        }
      });
      return [tr, detail];
    }),
  );

  clubBook = clubDistancesFromHoles(round.holes);
  els.clubsCard.hidden = clubBook.length === 0;
  els.clubList.replaceChildren(
    ...clubBook.map((c) => {
      const chip = document.createElement("span");
      chip.className = "club-chip";
      chip.textContent = `${c.club} ${c.typicalYards} y (${c.shots})`;
      return chip;
    }),
  );
  updateClubPick();

  els.phoneDebriefCard.hidden = !round.phoneDebrief;
  els.phoneDebrief.textContent = round.phoneDebrief || "";

  els.answers.replaceChildren();
  els.intro.hidden = true;
  els.roundSection.hidden = false;
  window.scrollTo({ top: 0, behavior: "smooth" });
}

function updateClubPick() {
  const yards = Number.parseInt(els.targetYards.value, 10);
  if (!yards) {
    els.clubPick.textContent = clubBook.length ? "Enter yards for a pick" : "";
    return;
  }
  const pick = suggestClub(yards, clubBook);
  els.clubPick.textContent = pick
    ? `${pick.club} · your typical ${pick.typicalYards} y (${pick.shots} shot${pick.shots === 1 ? "" : "s"})`
    : "No matching club";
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
    const blocked = unexpectedNumbers(text, ...guardSources);
    card.finish({ source, ms, text, blocked });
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
    finish({ source, ms, text, blocked }) {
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
      if (blocked.length === 0) {
        p.textContent = text;
      } else {
        article.classList.add("rejected");
        p.textContent =
          `Blocked invented number${blocked.length === 1 ? "" : "s"} (${blocked.join(", ")}): ` +
          "the model used a figure the app didn't compute, so its answer was discarded. The stats above are the facts. Try again.";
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
  if (window.location.hash) {
    history.replaceState(null, "", window.location.pathname + window.location.search);
  }
  els.roundSection.hidden = true;
  els.intro.hidden = false;
  els.input.focus();
});
els.toggleShots.addEventListener("click", () => {
  showAllShots = !showAllShots;
  els.toggleShots.textContent = showAllShots ? "Hide shots" : "Show shots";
  for (const row of els.holes.querySelectorAll("tr.hole-row")) {
    row.setAttribute("aria-expanded", String(showAllShots));
  }
  for (const detail of els.holes.querySelectorAll("tr.shot-detail")) {
    detail.hidden = !showAllShots;
  }
});
els.copyLink.addEventListener("click", async () => {
  if (!roundText) return;
  const url = `${window.location.origin}${window.location.pathname}${encodeRoundHash(roundText)}`;
  try {
    await navigator.clipboard.writeText(url);
    els.copyLink.textContent = "Copied share link";
  } catch {
    window.location.hash = encodeRoundHash(roundText);
    els.copyLink.textContent = "Link added to address bar";
  }
});
els.targetYards.addEventListener("input", updateClubPick);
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

function openFromHash() {
  const decoded = decodeRoundHash(window.location.hash);
  if (!decoded) return;
  els.input.value = decoded;
  showRound(decoded);
}

window.addEventListener("hashchange", openFromHash);
openFromHash();
refreshNanoStatus();
