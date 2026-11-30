// Pure logic for Rounds Review: read a round shared from the iPhone app,
// pull out the stats the phone computed, build prompts, and check that a
// model's answer uses only numbers the app computed. No Firebase here, so
// it runs under `node --test` as well as in the browser.

/** Every integer written as digits, in order ("7i 162 y, 3 of 4" -> [7, 162, 3, 4]). */
export function numbersIn(text) {
  return (String(text).match(/\d+/g) || []).map(Number);
}

/**
 * Numbers in `answer` that do not appear in any of `sources`. Empty when the
 * answer is grounded in computed facts (plus the golfer's own question).
 */
export function unexpectedNumbers(answer, ...sources) {
  const known = new Set(sources.flatMap(numbersIn));
  const seen = new Set();
  const unexpected = [];
  for (const n of numbersIn(answer)) {
    if (!known.has(n) && !seen.has(n)) {
      seen.add(n);
      unexpected.push(n);
    }
  }
  return unexpected;
}

/**
 * True when every number in `answer` also appears in one of the `sources`
 * (the computed facts, plus the golfer's own question). Same rule as
 * CaddieFacts.answerUsesOnlyKnownNumbers in RoundsKit.
 */
export function usesOnlyKnownNumbers(answer, ...sources) {
  return unexpectedNumbers(answer, ...sources).length === 0;
}

/** Encode shared-round text into a `#r=<base64url>` fragment. */
export function encodeRoundHash(text) {
  const bytes = new TextEncoder().encode(String(text));
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return "#r=" + btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** Decode `#r=<base64url>` from location.hash, or null if absent/invalid. */
export function decodeRoundHash(hash) {
  const raw = String(hash || "");
  const match = raw.match(/(?:^|[#&])r=([A-Za-z0-9_-]+)/);
  if (!match) return null;
  try {
    const b64 = match[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = b64 + "=".repeat((4 - (b64.length % 4)) % 4);
    const bin = atob(padded);
    const bytes = Uint8Array.from(bin, (c) => c.charCodeAt(0));
    return new TextDecoder("utf-8", { fatal: true }).decode(bytes);
  } catch {
    return null;
  }
}

/**
 * Median logged distance per non-putter club from parsed holes, matching
 * RoundsKit's ClubBook.distances (plain math, longest first).
 */
export function clubDistancesFromHoles(holes) {
  const byClub = new Map();
  for (const hole of holes || []) {
    for (const shot of hole.shots || []) {
      const parts = shot.split(" · ").map((s) => s.trim());
      const club = parts[0];
      if (!club || club === "Putter") continue;
      const yardPart = parts.find((p) => /^\d+\s*y$/i.test(p));
      if (!yardPart) continue;
      const yards = Number.parseInt(yardPart, 10);
      if (yards < 1 || yards > 450) continue;
      if (!byClub.has(club)) byClub.set(club, []);
      byClub.get(club).push(yards);
    }
  }
  const median = (values) => {
    const sorted = [...values].sort((a, b) => a - b);
    const mid = Math.floor(sorted.length / 2);
    if (sorted.length % 2 === 1) return sorted[mid];
    return Math.round((sorted[mid - 1] + sorted[mid]) / 2);
  };
  return [...byClub.entries()]
    .map(([club, yards]) => ({ club, typicalYards: median(yards), shots: yards.length }))
    .sort((a, b) => b.typicalYards - a.typicalYards || b.club.localeCompare(a.club));
}

/** Club whose median is closest to `yards`; ties favour the longer club. */
export function suggestClub(yards, book) {
  if (!Number.isFinite(yards) || yards <= 0 || !book?.length) return null;
  let best = null;
  for (const entry of book) {
    if (!best) {
      best = entry;
      continue;
    }
    const dBest = Math.abs(best.typicalYards - yards);
    const dEntry = Math.abs(entry.typicalYards - yards);
    if (dEntry < dBest || (dEntry === dBest && entry.typicalYards > best.typicalYards)) {
      best = entry;
    }
  }
  return best;
}

/**
 * Parse the text the iPhone app's Share button produces:
 *
 *   Rounds by StatLab: <course>
 *   <facts lines computed by RoundStats>
 *   Hole by hole:
 *   Hole 1, par 4: 4 strokes. Shots: Driver · 245 y · fairway; ...
 *   Debrief:            (optional)
 *   <debrief text>
 */
export function parseSharedRound(text) {
  const lines = String(text).replace(/\r/g, "").split("\n");
  const header = lines.findIndex((l) => /^Rounds by StatLab:/i.test(l.trim()));
  if (header === -1) {
    throw new Error('This does not look like a shared round. It should start with "Rounds by StatLab:".');
  }
  const course = lines[header].trim().replace(/^Rounds by StatLab:\s*/i, "") || "Untitled course";

  const debriefAt = lines.findIndex((l, i) => i > header && /^Debrief:\s*$/i.test(l.trim()));
  const body = lines.slice(header + 1, debriefAt === -1 ? undefined : debriefAt);
  const facts = body.join("\n").trim();
  const phoneDebrief = debriefAt === -1 ? null : lines.slice(debriefAt + 1).join("\n").trim() || null;

  const holes = [];
  for (const line of body) {
    const m = line.trim().match(/^Hole (\d+), par (\d+): (\d+) strokes?\.(?:\s*Shots:\s*(.*))?$/i);
    if (m) {
      holes.push({
        number: Number(m[1]),
        par: Number(m[2]),
        strokes: Number(m[3]),
        shots: m[4] ? m[4].split(";").map((s) => s.trim()).filter(Boolean) : [],
      });
    }
  }

  const find = (re) => {
    const m = facts.match(re);
    return m ? m.slice(1) : null;
  };
  const strokes = find(/Strokes: (\d+) against par (\d+) \(([^)]+)\)/);
  const fairways = find(/Fairways hit: (\d+) of (\d+)/);
  const greens = find(/Greens in regulation: (\d+) of (\d+)/);
  const putts = find(/Putts: (\d+)/);
  const holesPlayed = find(/Holes played: (\d+)/);
  const teeMisses = find(/Tee shot misses: (.+)/);
  const penalties = find(/Penalty strokes: (\d+)/);

  return {
    course,
    facts,
    phoneDebrief,
    holes,
    stats: {
      holesPlayed: holesPlayed ? Number(holesPlayed[0]) : holes.length,
      strokes: strokes ? Number(strokes[0]) : null,
      par: strokes ? Number(strokes[1]) : null,
      toPar: strokes ? strokes[2] : null,
      fairways: fairways ? { hit: Number(fairways[0]), of: Number(fairways[1]) } : null,
      greens: greens ? { hit: Number(greens[0]), of: Number(greens[1]) } : null,
      putts: putts ? Number(putts[0]) : null,
      penalties: penalties ? Number(penalties[0]) : 0,
      teeMisses: teeMisses ? teeMisses[0] : null,
    },
  };
}

// Instructions go inside the prompt text (not a system instruction) so the
// on-device and cloud models receive exactly the same request.
const RULES =
  "Use ONLY the facts given. Refer to holes and clubs only as they appear in the facts. " +
  "Do not use any number that is not in the facts. Do not mention strokes gained, handicaps or benchmarks.";

export function debriefPrompt(facts) {
  return (
    "You are a supportive golf coach writing a short debrief after a round. " +
    "Write three short paragraphs: what went well, what cost the most strokes, and one practice focus for next time. " +
    RULES +
    "\n\nFacts computed by the app:\n" +
    facts
  );
}

export function askPrompt(facts, question) {
  return (
    "You are a golf coach answering a golfer's question about their round in at most three sentences. " +
    RULES +
    "\n\nFacts computed by the app:\n" +
    facts +
    "\n\nQuestion: " +
    question
  );
}

/** A fictional nine-hole round in the exact format the iPhone app shares. */
export const SAMPLE_ROUND = `Rounds by StatLab: Sample Course (front nine)

Holes played: 9
Strokes: 41 against par 36 (+5)
Fairways hit: 4 of 7
Greens in regulation: 5 of 9
Putts: 19
Tee shot misses: right 3
Other full-shot misses: left 1, right 2, short 1, long 1
Missed shots by club: Driver right, 7i right, 3W left, Driver right, 8i short, 5i right, Driver right, 9i long

Hole by hole:
Hole 1, par 4: 4 strokes. Shots: Driver · 245 y · fairway; 8i · 150 y · green; Putter; Putter · holed
Hole 2, par 4: 5 strokes. Shots: Driver · 230 y · right · rough; 7i · 160 y · right · bunker; SW · green; Putter; Putter · holed
Hole 3, par 3: 3 strokes. Shots: 6i · 170 y · green; Putter; Putter · holed
Hole 4, par 5: 5 strokes. Shots: Driver · 250 y · fairway; 3W · 210 y · left · rough; 9i · 135 y · green; Putter; Putter · holed
Hole 5, par 4: 6 strokes. Shots: Driver · 220 y · right · trees; PW · rough; 8i · 145 y · short · fringe; Putter; Putter; Putter · holed
Hole 6, par 3: 4 strokes. Shots: 5i · 185 y · right · bunker; SW · green; Putter; Putter · holed
Hole 7, par 4: 4 strokes. Shots: Driver · 240 y · fairway; PW · 115 y · green; Putter; Putter · holed
Hole 8, par 5: 6 strokes. Shots: Driver · 235 y · right · rough; 5H · 190 y · rough; 9i · 130 y · long · fringe; PW · green; Putter; Putter · holed
Hole 9, par 4: 4 strokes. Shots: Driver · 255 y · fairway; GW · 100 y · green; Putter; Putter · holed`;
