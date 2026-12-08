import { Capacitor, registerPlugin } from "@capacitor/core";

// iOS Live Activity (lock screen + Dynamic Island) for the Focus timer.
// Native side: ios/App/App/LiveActivityPlugin.swift. No-op elsewhere.
const LiveActivity = registerPlugin("LiveActivity");
const isIos = Capacitor.getPlatform() === "ios";

export function startFocusActivity(title, endsAt) {
  if (!isIos) return;
  LiveActivity.start({ title, endsAt: endsAt.getTime() }).catch(() => {});
}

export function endFocusActivity() {
  if (!isIos) return;
  LiveActivity.end().catch(() => {});
}
