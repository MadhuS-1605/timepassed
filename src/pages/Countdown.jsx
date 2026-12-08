import { useEffect, useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { useTheme } from "@mui/material/styles";
import { Capacitor } from "@capacitor/core";
import dayjs from "dayjs";
import PageShell from "@/components/PageShell";
import { SITE_URL } from "@/lib/brandImage";
import { trackEvent } from "@/lib/analytics";

export const PLAY_URL =
  "https://play.google.com/store/apps/details?id=com.timepassed.app&utm_source=countdown";

/** Public link for a countdown: timepassed.wtf/c?t=Trip&d=2027-01-10T00:00:00Z */
export const countdownUrl = (title, date) =>
  `${SITE_URL}/c?${new URLSearchParams({ t: title, d: date })}`;

export default function Countdown() {
  const theme = useTheme();
  const navigate = useNavigate();
  const [params] = useSearchParams();
  const title = (params.get("t") || "").slice(0, 80);
  const target = dayjs(params.get("d"));
  const [now, setNow] = useState(dayjs());

  useEffect(() => {
    trackEvent("countdown_link_opened");
    const t = setInterval(() => setNow(dayjs()), 1000);
    return () => clearInterval(t);
  }, []);

  if (!title || !target.isValid()) {
    return (
      <PageShell>
        <div className="section-title">Countdown not found</div>
      </PageShell>
    );
  }

  const past = target.isBefore(now);
  const ms = Math.abs(target.diff(now));
  const parts = [
    ["Days", Math.floor(ms / 86400000)],
    ["Hours", Math.floor(ms / 3600000) % 24],
    ["Mins", Math.floor(ms / 60000) % 60],
    ["Secs", Math.floor(ms / 1000) % 60],
  ];

  const addToMine = () => {
    let events = [];
    try {
      events = JSON.parse(localStorage.getItem("savedEvents") || "[]");
    } catch {
      events = [];
    }
    const date = target.toISOString();
    if (!events.some((e) => e.title === title && e.date === date)) {
      events.push({ id: Date.now(), title, date, createdAt: new Date().toISOString() });
      events.sort((a, b) => new Date(a.date) - new Date(b.date));
      localStorage.setItem("savedEvents", JSON.stringify(events));
    }
    trackEvent("countdown_link_saved");
    navigate("/events");
  };

  const btn = {
    padding: "0.9rem 1.4rem",
    borderRadius: 999,
    fontWeight: 700,
    fontSize: "1rem",
    cursor: "pointer",
    textDecoration: "none",
    textAlign: "center",
  };

  return (
    <PageShell contentStyle={{ minHeight: "80vh", justifyContent: "center" }}>
      <div className="card" style={{ width: "100%", maxWidth: 480, textAlign: "center" }}>
        <div style={{ color: theme.palette.text.secondary, fontSize: "0.8rem", letterSpacing: 2, textTransform: "uppercase" }}>
          {past ? "Time since" : "Counting down to"}
        </div>
        <h2 style={{ margin: "0.5rem 0 0.25rem" }}>{title}</h2>
        <div style={{ color: theme.palette.text.secondary, fontSize: "0.85rem", marginBottom: "1.25rem" }}>
          {target.format("ddd, D MMM YYYY · h:mm A")}
        </div>
        <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: "0.5rem" }}>
          {parts.map(([label, v]) => (
            <div key={label}>
              <div className="stat-value">{v}</div>
              <div className="stat-label">{label}</div>
            </div>
          ))}
        </div>
      </div>

      <div style={{ display: "flex", flexDirection: "column", gap: "0.75rem", width: "100%", maxWidth: 480, marginTop: "1.25rem" }}>
        {!Capacitor.isNativePlatform() && (
          <a
            href={PLAY_URL}
            onClick={() => trackEvent("countdown_link_get_app")}
            style={{ ...btn, background: theme.palette.text.primary, color: theme.palette.background.default }}
          >
            Get TimePassed on Google Play
          </a>
        )}
        <button
          onClick={addToMine}
          style={{ ...btn, background: "transparent", color: theme.palette.text.primary, border: `1px solid ${theme.palette.divider}` }}
        >
          Add to my countdowns
        </button>
      </div>
    </PageShell>
  );
}
