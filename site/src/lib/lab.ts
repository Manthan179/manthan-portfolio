// One client for the live lab, shared by the cluster map, the terminal and the stats.
// Everything it reports comes from the real API; nothing is simulated.

export type Pod = {
  name: string; phase: string; ready: boolean; terminating: boolean;
  restarts: number; age_seconds: number; node?: string;
};
export type Slo = {
  target_availability: number; availability_7d: number | null; p95_latency_ms_1h: number | null;
  requests_per_min: number | null; pod_restarts_24h: number | null; chaos_kills_7d: number | null;
};
export type Status = { version: string; commit: string; served_by: { pod: string; node: string }; uptime_seconds: number };
export type LabState = "connecting" | "up" | "recovering" | "down";

type Events = {
  pods: { pods: Pod[]; servedBy: string };
  slo: Slo;
  status: Status;
  state: LabState;
  request: { path: string; servedBy?: string; ok: boolean };
  killed: { victim: string; by: string };
  recovered: { seconds: number; newPod: string };
};
type Handler<K extends keyof Events> = (v: Events[K]) => void;

const DEFAULT_API = "https://api.manthanprajapati.com";

export class Lab {
  api: string;
  pods: Pod[] = [];
  servedBy = "";
  slo: Slo | null = null;
  status: Status | null = null;
  state: LabState = "connecting";
  private failures = 0;
  private handlers: { [K in keyof Events]?: Handler<K>[] } = {};
  private timers: number[] = [];
  private recovery: { victim: string; start: number; sawUnhealthy: boolean } | null = null;

  constructor(api?: string) {
    this.api = new URLSearchParams(location.search).get("api") ?? api ?? DEFAULT_API;
    // Never spin forever: no answer within 5 s means the lab is resting.
    setTimeout(() => { if (this.state === "connecting") this.setState("down"); }, 5000);
    document.addEventListener("visibilitychange", () => (document.hidden ? this.stop() : this.start()));
  }

  on<K extends keyof Events>(ev: K, fn: Handler<K>) { ((this.handlers[ev] ??= []) as Handler<K>[]).push(fn); }
  private emit<K extends keyof Events>(ev: K, v: Events[K]) {
    // A failing widget must never break polling for the others.
    (this.handlers[ev] as Handler<K>[] | undefined)?.forEach((f) => { try { f(v); } catch (e) { console.error(`lab "${ev}" handler failed`, e); } });
  }

  get healthy() { return this.pods.length > 0 && this.pods.every((p) => p.ready && !p.terminating); }
  get recovering() { return this.recovery !== null; }

  async call(path: string, init?: RequestInit) {
    const ctrl = new AbortController();
    const t = setTimeout(() => ctrl.abort(), 4500);
    try {
      const r = await fetch(this.api + path, { ...init, signal: ctrl.signal });
      const body = await r.json().catch(() => ({}));
      const servedBy = body?.served_by?.pod ?? body?.served_by;
      this.emit("request", { path, servedBy: typeof servedBy === "string" ? servedBy : undefined, ok: r.ok });
      if (!r.ok) throw Object.assign(new Error(body.detail ?? r.statusText), { status: r.status, body });
      return body;
    } finally { clearTimeout(t); }
  }

  private setState(s: LabState) { if (s !== this.state) { this.state = s; this.emit("state", s); } }

  async pollPods() {
    try {
      const d = await this.call("/api/pods");
      this.pods = (d.pods as Pod[]).sort((a, b) => a.name.localeCompare(b.name));
      this.servedBy = d.served_by;
      this.failures = 0;
      this.emit("pods", { pods: this.pods, servedBy: this.servedBy });
      this.setState(this.healthy ? "up" : "recovering");
      if (this.recovery) {
        if (!this.healthy) this.recovery.sawUnhealthy = true;
        else if (this.recovery.sawUnhealthy || !this.pods.some((p) => p.name === this.recovery!.victim)) {
          const seconds = (performance.now() - this.recovery.start) / 1000;
          const newest = this.pods.reduce((a, b) => (a.age_seconds < b.age_seconds ? a : b));
          this.recovery = null;
          this.emit("recovered", { seconds, newPod: newest.name });
        }
      }
    } catch {
      // Before the first success, one failure is enough; once live, allow one blip.
      if (++this.failures >= (this.state === "connecting" ? 1 : 2)) this.setState("down");
    }
  }

  async pollStatus() {
    try { this.status = await this.call("/api/status"); this.emit("status", this.status!); } catch { /* pods poll owns state */ }
    try { this.slo = await this.call("/api/slo"); this.emit("slo", this.slo!); } catch { /* Prometheus may be warming up */ }
  }

  /** Delete one pod. Resolves with the victim's name or throws with a human message. */
  async kill(name?: string): Promise<string> {
    try {
      const q = name ? `?name=${encodeURIComponent(name)}` : "";
      const r = await this.call(`/api/chaos/kill-pod${q}`, { method: "POST" });
      this.recovery = { victim: r.killed, start: performance.now(), sawUnhealthy: false };
      this.emit("killed", { victim: r.killed, by: r.served_by });
      setTimeout(() => { if (this.recovery?.victim === r.killed) this.recovery = null; }, 90000);
      this.pollPods();
      return r.killed;
    } catch (e: any) {
      if (e.status === 429) throw new Error("Someone just did that. Give it a few seconds.");
      if (e.status === 404) throw new Error("That pod is already gone. Pick another one.");
      if (e.status === 409) throw new Error("A pod is still recovering. Wait until all of them are Ready.");
      throw new Error("Couldn't reach the cluster. Try again in a moment.");
    }
  }

  start() {
    this.stop();
    this.pollPods(); this.pollStatus();
    this.timers = [window.setInterval(() => this.pollPods(), 2000), window.setInterval(() => this.pollStatus(), 15000)];
  }
  stop() { this.timers.forEach(clearInterval); this.timers = []; }
}

export const shortPod = (n: string) => n.replace(/^pulse-[a-z0-9]+-/, "");
export const fmtAge = (s: number) =>
  s < 60 ? `${s}s` : s < 3600 ? `${Math.floor(s / 60)}m` : s < 86400 ? `${Math.floor(s / 3600)}h` : `${Math.floor(s / 86400)}d`;

let shared: Lab | null = null;
export function getLab(api?: string) {
  if (!shared) { shared = new Lab(api); shared.start(); }
  return shared;
}
