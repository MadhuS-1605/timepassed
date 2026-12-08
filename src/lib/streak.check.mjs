// Run: node src/lib/streak.check.mjs
import assert from "node:assert/strict";
import { computeStreak } from "./streak.js";

const T = "2026-12-10";
const s = (dates) => computeStreak(dates, T);

assert.equal(s([]).streak, 0);
assert.equal(s(["2026-12-10", "2026-12-09", "2026-12-08"]).streak, 3);
// today not done yet → streak from yesterday still alive
assert.equal(s(["2026-12-09", "2026-12-08"]).streak, 2);
// one missed day (12-09) is frozen
assert.deepEqual(s(["2026-12-10", "2026-12-08", "2026-12-07"]), { streak: 3, frozen: ["2026-12-09"] });
// two missed days in a row → broken
assert.equal(s(["2026-12-10", "2026-12-07"]).streak, 1);
// second miss within 7 days of the first → broken there
assert.equal(s(["2026-12-10", "2026-12-08", "2026-12-06", "2026-12-05"]).streak, 2);
// misses 7+ days apart → both frozen
const long = ["2026-12-10", "2026-12-08", "2026-12-07", "2026-12-06", "2026-12-05", "2026-12-04", "2026-12-03", "2026-12-01"];
assert.deepEqual(s(long), { streak: 8, frozen: ["2026-12-09", "2026-12-02"] });
console.log("streak ok");
