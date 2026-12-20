import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";
import { inTime } from "../../shared/helpers";

export const COLLECTION = "sweeper";
const READ_WAIT_MS = 5000;
const MAX_DATE_MS = 8.64e15;

export const DEFAULT_INTERVAL_S = 180;
const MIN_INTERVAL_S = 60;
const MAX_INTERVAL_S = 600;
const MAX_THREADS = 16;
const MAX_V2_SHADOW = 100;
// Longer than any lease the sweeper writes
const LONGEST_LEASE_MS = 2 * MAX_INTERVAL_S * 1000 + 60 * 1000;

export interface SweeperControl {
  owner: "functions" | "sweeper";
  owner_since: number;
  interval_s: number;
  send: boolean;
  write: boolean;
  concurrency: number;
  threads: number;
  auto_back: boolean;
  max_ip_blocks: number;
  max_rate_limits: number;
  max_pass_ratio: number;
  trace_percent: number;
  // Players read from Torn API v2
  v2_percent: number;
  // V1 players compared with v2 each pass
  v2_shadow_count: number;
}

export interface SweeperLease {
  holder: string;
  expires_at: number;
}

interface Ownership {
  control: SweeperControl | null;
  lease: SweeperLease | null;
}

type Claim = "taken" | "renewed" | "busy";

export interface LeaseStore {
  // Reads the control in the same transaction
  claim(holder: string, nowMs: number, restS?: number): Promise<{ claim: Claim; control: SweeperControl }>;
  release(holder: string): Promise<void>;
}

export function controlFrom(data: admin.firestore.DocumentData | undefined): SweeperControl | null {
  if (!data) return null;
  const positive = (value: unknown, fallback: number) =>
    typeof value === "number" && Number.isFinite(value) && value > 0 ? value : fallback;
  const atLeastZero = (value: unknown, fallback: number) =>
    typeof value === "number" && Number.isFinite(value) && value >= 0 ? value : fallback;
  return {
    owner: data.owner === "sweeper" ? "sweeper" : "functions",
    owner_since: typeof data.owner_since === "number" ? data.owner_since : 0,
    interval_s: Math.min(MAX_INTERVAL_S, Math.max(MIN_INTERVAL_S, positive(data.interval_s, DEFAULT_INTERVAL_S))),
    send: data.send === true,
    write: data.write === true,
    concurrency: Math.floor(positive(data.concurrency, 500)) || 1,
    threads: Math.min(MAX_THREADS, Math.floor(positive(data.threads, 1)) || 1),
    auto_back: data.auto_back !== false,
    max_ip_blocks: atLeastZero(data.max_ip_blocks, 0),
    max_rate_limits: atLeastZero(data.max_rate_limits, 100),
    max_pass_ratio: positive(data.max_pass_ratio, 0.8),
    trace_percent: Math.min(100, atLeastZero(data.trace_percent, 0)),
    v2_percent: Math.min(100, atLeastZero(data.v2_percent, 0)),
    v2_shadow_count: Math.min(MAX_V2_SHADOW, Math.floor(atLeastZero(data.v2_shadow_count, 0))),
  };
}

// No valid expiry counts as expired
export function leaseFrom(data: admin.firestore.DocumentData | undefined): SweeperLease | null {
  if (!data) return null;
  const expires = data.expires_at;
  return {
    holder: typeof data.holder === "string" ? data.holder : "",
    expires_at: Number.isFinite(expires) && Math.abs(expires) <= MAX_DATE_MS ? expires : 0,
  };
}

export function claimFor(current: SweeperLease | null, holder: string, nowMs: number): Claim {
  const alive = current !== null && current.expires_at > nowMs;
  if (alive && current.holder !== holder) return "busy";
  return alive ? "renewed" : "taken";
}

// Two intervals or two rests
export function leaseUntil(nowMs: number, control: SweeperControl, restS = 0): number {
  return nowMs + 2 * Math.max(control.interval_s, restS) * 1000;
}

export function firestoreLease(db: admin.firestore.Firestore): LeaseStore {
  const leaseRef = db.collection(COLLECTION).doc("lease");
  const controlRef = db.collection(COLLECTION).doc("control");
  return {
    claim: (holder, nowMs, restS) =>
      db.runTransaction(async (t) => {
        const [lease, controlDoc] = await t.getAll(leaseRef, controlRef);
        const control = controlFrom(controlDoc.data() ?? {}) as SweeperControl;
        const claim = claimFor(leaseFrom(lease.data()), holder, nowMs);
        if (claim !== "busy") t.set(leaseRef, { holder, expires_at: leaseUntil(nowMs, control, restS) });
        return { claim, control };
      }),
    release: (holder) =>
      db.runTransaction(async (t) => {
        const lease = leaseFrom((await t.get(leaseRef)).data());
        if (lease?.holder === holder) t.delete(leaseRef);
      }),
  };
}

// Undefined when unreadable
export function functionsSweep(ownership: Ownership | undefined, nowMs: number): { sweep: boolean; note?: string } {
  if (!ownership) return { sweep: true, note: "sweeper ownership unreadable, sweeping as usual" };
  const { control, lease } = ownership;
  const until = lease ? new Date(lease.expires_at).toISOString() : "";
  if (lease && lease.expires_at > nowMs + LONGEST_LEASE_MS) {
    return { sweep: true, note: `sweeper lease of ${lease.holder} runs until ${until}, too far ahead to trust, functions sweep` };
  }
  if (!control || control.owner !== "sweeper") {
    // Its calls in flight still send
    if (lease && lease.expires_at >= nowMs) {
      return { sweep: false, note: `sweeper still holds the lease (${lease.holder} until ${until}), waiting` };
    }
    return { sweep: true };
  }
  if (!lease) return { sweep: true, note: "sweeper owns the pass but holds no lease, functions take over" };
  if (lease.expires_at < nowMs) {
    return { sweep: true, note: `sweeper lease of ${lease.holder} expired at ${until}, functions take over` };
  }
  return { sweep: false, note: `sweeper owns the pass (${lease.holder} until ${until}), skipping` };
}

export interface ControlSource {
  current(): SweeperControl;
  changed(): Promise<void>;
  back(reason: string): Promise<void>;
}

// Defaults until the first snapshot
export class ControlWatch implements ControlSource {
  private latest = controlFrom({}) as SweeperControl;
  private unsubscribe?: () => void;
  private wake: () => void = () => undefined;
  private nextChange = new Promise<void>((resolve) => (this.wake = resolve));

  constructor(private readonly db: admin.firestore.Firestore) {}

  current(): SweeperControl {
    if (!this.unsubscribe) this.open();
    return this.latest;
  }

  changed(): Promise<void> {
    return this.nextChange;
  }

  async back(reason: string) {
    await this.db.collection(COLLECTION).doc("control").set({ interval_s: DEFAULT_INTERVAL_S, back_reason: reason }, { merge: true });
  }

  close() {
    this.unsubscribe?.();
    this.unsubscribe = undefined;
  }

  private open() {
    this.unsubscribe = this.db
      .collection(COLLECTION)
      .doc("control")
      .onSnapshot(
        (snapshot) => {
          this.latest = controlFrom(snapshot.data() ?? {}) as SweeperControl;
          const wake = this.wake;
          this.nextChange = new Promise<void>((resolve) => (this.wake = resolve));
          wake();
        },
        (error) => {
          logger.warn(`Sweeper control listener failed, keeping the last control: ${error}`);
          this.unsubscribe = undefined;
        }
      );
  }
}

export async function functionsOwnPass(
  label: string,
  db: admin.firestore.Firestore = admin.firestore()
): Promise<{ sweep: boolean; tracePercent: number; v2Percent: number }> {
  let ownership: Ownership | undefined;
  let readError = "";
  try {
    const [control, lease] = await inTime(
      db.getAll(db.collection(COLLECTION).doc("control"), db.collection(COLLECTION).doc("lease")),
      READ_WAIT_MS,
      "Firestore timeout"
    );
    ownership = { control: controlFrom(control.data()), lease: leaseFrom(lease.data()) };
  } catch (e) {
    readError = `: ${e}`;
  }
  const { sweep, note } = functionsSweep(ownership, Date.now());
  if (note && sweep) logger.warn(`${label}: ${note}${readError}`);
  if (note && !sweep) logger.info(`${label}: ${note}`);
  return {
    sweep,
    tracePercent: ownership?.control?.trace_percent ?? 0,
    v2Percent: ownership?.control?.v2_percent ?? 0,
  };
}
