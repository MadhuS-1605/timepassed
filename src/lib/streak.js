// Habit streaks with an automatic "streak freeze": one missed day per 7 days
// is bridged (keeps the streak alive, doesn't add to it). Dates are the
// "YYYY-MM-DD" strings habits already store.

const DAY = 86400000;
const shift = (d, n) =>
  new Date(Date.parse(`${d}T00:00:00Z`) + n * DAY).toISOString().slice(0, 10);
const gap = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / DAY);

export const FREEZE_EVERY_DAYS = 7;

export const todayKey = () => new Date().toISOString().split("T")[0];

/** @returns {{ streak: number, frozen: string[] }} frozen = bridged days, newest first */
export function computeStreak(dates, today = todayKey()) {
  const done = new Set(dates || []);
  // Today still counts as "in progress": start from yesterday if not done yet.
  let day = done.has(today) ? today : shift(today, -1);
  let streak = 0;
  const frozen = [];
  for (;;) {
    if (done.has(day)) {
      streak++;
    } else if (
      done.has(shift(day, -1)) &&
      (!frozen.length || gap(day, frozen[frozen.length - 1]) >= FREEZE_EVERY_DAYS)
    ) {
      frozen.push(day);
    } else {
      break;
    }
    day = shift(day, -1);
  }
  return { streak, frozen };
}
