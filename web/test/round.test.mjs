import { test } from "node:test";
import assert from "node:assert/strict";
import {
  numbersIn,
  unexpectedNumbers,
  usesOnlyKnownNumbers,
  encodeRoundHash,
  decodeRoundHash,
  clubDistancesFromHoles,
  suggestClub,
  parseSharedRound,
  debriefPrompt,
  askPrompt,
  SAMPLE_ROUND,
} from "../public/round.js";

test("numbersIn pulls every integer", () => {
  assert.deepEqual(numbersIn("7i 162 y, 3 of 4"), [7, 162, 3, 4]);
  assert.deepEqual(numbersIn("no digits"), []);
});

test("number guard passes known numbers and fails invented ones", () => {
  const facts = "Putts: 19\nFairways hit: 4 of 7";
  assert.ok(usesOnlyKnownNumbers("You hit 4 of 7 fairways and had 19 putts.", facts));
  assert.ok(!usesOnlyKnownNumbers("You lost 2.4 strokes to the field.", facts));
  assert.ok(!usesOnlyKnownNumbers("You hit 57% of fairways.", facts));
  // A number from the golfer's own question is allowed.
  assert.ok(usesOnlyKnownNumbers("From 150, take what the facts say.", facts, "what club from 150?"));
});

test("sample round parses into the phone's computed stats", () => {
  const round = parseSharedRound(SAMPLE_ROUND);
  assert.equal(round.course, "Sample Course (front nine)");
  assert.equal(round.holes.length, 9);
  assert.equal(round.stats.strokes, 41);
  assert.equal(round.stats.par, 36);
  assert.equal(round.stats.toPar, "+5");
  assert.deepEqual(round.stats.fairways, { hit: 4, of: 7 });
  assert.deepEqual(round.stats.greens, { hit: 5, of: 9 });
  assert.equal(round.stats.putts, 19);
  assert.equal(round.stats.teeMisses, "right 3");
  assert.equal(round.phoneDebrief, null);
});

test("sample round is internally consistent", () => {
  const round = parseSharedRound(SAMPLE_ROUND);
  const strokes = round.holes.reduce((s, h) => s + h.strokes, 0);
  const par = round.holes.reduce((s, h) => s + h.par, 0);
  assert.equal(strokes, round.stats.strokes);
  assert.equal(par, round.stats.par);
  for (const hole of round.holes) assert.equal(hole.shots.length, hole.strokes, `hole ${hole.number}`);
  const putts = round.holes.flatMap((h) => h.shots).filter((s) => s.startsWith("Putter")).length;
  assert.equal(putts, round.stats.putts);
});

test("a phone debrief after the facts is kept apart", () => {
  const round = parseSharedRound(SAMPLE_ROUND + "\n\nDebrief:\nNice round.");
  assert.equal(round.phoneDebrief, "Nice round.");
  assert.ok(!round.facts.includes("Nice round"));
});

test("text that is not a shared round is rejected", () => {
  assert.throws(() => parseSharedRound("hello"), /Rounds by StatLab/);
});

test("prompts carry the facts and the rules", () => {
  const facts = parseSharedRound(SAMPLE_ROUND).facts;
  assert.match(debriefPrompt(facts), /Putts: 19/);
  assert.match(debriefPrompt(facts), /Do not use any number/);
  assert.match(askPrompt(facts, "Why did I miss right?"), /Question: Why did I miss right\?/);
});

test("unexpectedNumbers returns distinct invented figures", () => {
  const facts = "Putts: 19\nFairways hit: 4 of 7";
  assert.deepEqual(unexpectedNumbers("4 of 7 fairways, 19 putts", facts), []);
  assert.deepEqual(unexpectedNumbers("57% fairways and 2.8 strokes gained (57%)", facts), [57, 2, 8]);
});

test("URL hash round-trip preserves UTF-8 shared rounds", () => {
  const hash = encodeRoundHash(SAMPLE_ROUND);
  assert.ok(hash.startsWith("#r="));
  assert.equal(decodeRoundHash(hash), SAMPLE_ROUND);
  assert.equal(decodeRoundHash(""), null);
  assert.equal(decodeRoundHash("#r=!!!"), null);
});

test("clubDistancesFromHoles and suggestClub match ClubBook plain math", () => {
  const round = parseSharedRound(SAMPLE_ROUND);
  const book = clubDistancesFromHoles(round.holes);
  assert.equal(book[0].club, "Driver");
  assert.equal(book[0].shots, 7);
  assert.equal(book[0].typicalYards, 240);
  assert.equal(suggestClub(150, book)?.club, "8i");
  assert.equal(suggestClub(200, book)?.club, "3W");
});
