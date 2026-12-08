import { Capacitor } from "@capacitor/core";
import { AppReview } from "@capawesome/capacitor-app-review";
import { trackEvent } from "./analytics";

const KEY = "review_asked_at";
const GAP_MS = 60 * 86400000; // the OS rate-limits too; this keeps us polite

/** Ask for a store rating at a happy moment (streak milestone, goal done). */
export async function maybeAskForReview(reason) {
  if (!Capacitor.isNativePlatform()) return;
  const last = Number(localStorage.getItem(KEY) || 0);
  if (Date.now() - last < GAP_MS) return;
  localStorage.setItem(KEY, String(Date.now()));
  try {
    await AppReview.requestReview();
    trackEvent("review_prompted", { reason });
  } catch (e) {
    console.debug("review prompt skipped", e);
  }
}
