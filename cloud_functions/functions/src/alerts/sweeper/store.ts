import * as admin from "firebase-admin";
import { FieldValue } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import type { SubscriberQuery, SweepGroup } from "../pass";
import type { Subscriber } from "../subscriber";

const SILENT_MS = 15 * 60 * 1000;

// Written by the alerts pass itself
// Shares and work targets are settings
const STATE_FIELDS = [
  "energyLastCheckFull",
  "nerveLastCheckFull",
  "lifeLastCheckFull",
  "travelTimeArrival",
  "travelTimeNotification",
  "travelDestination",
  "flightArrival",
  "flightDestination",
  "flightDeparted",
  "hospitalLastStatus",
  "drugsInfluence",
  "medicalInfluence",
  "boosterInfluence",
  "racingSent",
  "knownMessages",
  "knownEvents",
  "abroadLandingTs",
  "abroadIntervalsSent",
  "verifiedPlayerId",
  "verifiedFaction",
  "verifiedAt",
  "verifiedName",
];

// Keys from players, times from the pass
const ALERT_MAPS = ["restockActiveAlerts", "cityShopActiveAlerts"];

export interface DocChange {
  type: "added" | "modified" | "removed";
  id: string;
  data: Record<string, any>;
}

export type Listen = (
  query: SubscriberQuery,
  onChanges: (changes: DocChange[]) => void,
  onError: (error: unknown) => void
) => () => void;

interface Listener {
  query: SubscriberQuery;
  docs: Map<string, any>;
  ready: boolean;
  failed: boolean;
  lastEventMs: number;
  generation: number;
  unsubscribe?: () => void;
  // The old one, kept while reopening
  unsubscribeKept?: () => void;
}

export function firestoreListen(db: admin.firestore.Firestore): Listen {
  return (query, onChanges, onError) =>
    query.query(db.collection("players")).onSnapshot(
      (snapshot) => onChanges(snapshot.docChanges().map((c) => ({ type: c.type, id: c.doc.id, data: c.doc.data() }))),
      onError
    );
}

export function applyUpdates(doc: Record<string, any>, updates: Record<string, any>): Record<string, any> {
  const result = { ...doc };
  for (const [path, value] of Object.entries(updates)) {
    const remove = value instanceof FieldValue;
    if (remove && !value.isEqual(FieldValue.delete())) throw new Error(`Unsupported field value at ${path}`);
    const parts = path.split(".");
    const last = parts.pop() as string;
    let target: Record<string, any> | undefined = result;
    for (const part of parts) {
      const inner: any = target[part];
      if (remove && !isMap(inner)) {
        target = undefined;
        break;
      }
      target[part] = isMap(inner) ? { ...inner } : {};
      target = target[part];
    }
    if (!target) continue;
    if (remove) {
      delete target[last];
    } else {
      target[last] = value;
    }
  }
  return result;
}

function isMap(value: unknown): value is Record<string, any> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function keepSweepState(copy: Record<string, any>, incoming: Record<string, any>): Record<string, any> {
  const result = { ...incoming };
  for (const field of STATE_FIELDS) {
    if (field in copy) result[field] = copy[field];
    else delete result[field];
  }
  for (const field of ALERT_MAPS) {
    const theirs = incoming[field];
    if (!isMap(theirs)) continue;
    const mine = isMap(copy[field]) ? copy[field] : {};
    result[field] = Object.fromEntries(Object.keys(theirs).map((key) => [key, key in mine ? mine[key] : theirs[key]]));
  }
  const headsUp = copy.cityShopHeadsUp;
  if (isMap(headsUp)) {
    const active = isMap(result.cityShopActiveAlerts) ? result.cityShopActiveAlerts : {};
    result.cityShopHeadsUp = Object.fromEntries(Object.entries(headsUp).filter(([key]) => key in active));
  } else if ("cityShopHeadsUp" in copy) {
    result.cityShopHeadsUp = headsUp;
  } else {
    delete result.cityShopHeadsUp;
  }
  return result;
}

export class SubscriberStore {
  private readonly listeners: Listener[];
  private shadowKept = false;

  constructor(
    queries: SubscriberQuery[],
    private readonly listen: Listen,
    private readonly nowMs: () => number,
    private readonly shadow: () => boolean
  ) {
    this.listeners = queries.map((query) => ({ query, docs: new Map(), ready: false, failed: true, lastEventMs: 0, generation: 0 }));
  }

  // Silent listeners keep their copy meanwhile
  heal() {
    // Writing starts again from Firestore
    const resync = this.shadowKept && !this.shadow();
    if (resync) this.shadowKept = false;
    for (const listener of this.listeners) {
      if (listener.failed || resync) {
        this.open(listener, false);
      } else if (listener.ready && this.nowMs() - listener.lastEventMs > SILENT_MS) {
        logger.info(`Sweeper listener for ${listener.query.label} silent for 15 min, reopening`);
        this.open(listener, true);
      }
    }
  }

  problem(): string | undefined {
    const down = this.listeners.filter((l) => !l.query.optional && (l.failed || !l.ready));
    if (down.length > 0) return `${down.length} of ${this.listeners.length} listeners without a full snapshot`;
    return undefined;
  }

  groups(): SweepGroup[] {
    const byUid = new Map<string, { label: string; subscriber: Subscriber }>();
    for (const { query, docs, ready, failed } of this.listeners) {
      if (!ready || failed) continue;
      for (const [uid, subscriber] of docs) {
        if (!query.keep || query.keep(subscriber)) byUid.set(uid, { label: query.label, subscriber });
      }
    }
    const groups = new Map<string, any[]>();
    for (const { label, subscriber } of byUid.values()) {
      if (!groups.has(label)) groups.set(label, []);
      groups.get(label)?.push(subscriber);
    }
    return Array.from(groups, ([label, subscribers]) => ({ label, subscribers }));
  }

  apply(uid: string, updates: Record<string, any>) {
    const shadow = this.shadow();
    for (const { docs } of this.listeners) {
      const doc = docs.get(uid);
      if (!doc) continue;
      docs.set(uid, applyUpdates(doc, updates));
      if (shadow) this.shadowKept = true;
    }
  }

  close() {
    for (const listener of this.listeners) {
      listener.unsubscribe?.();
      listener.unsubscribe = undefined;
      this.dropKept(listener);
    }
  }

  private open(listener: Listener, keepCopy: boolean) {
    if (keepCopy && !listener.unsubscribeKept) {
      listener.unsubscribeKept = listener.unsubscribe;
    } else {
      listener.unsubscribe?.();
    }
    if (!keepCopy) {
      this.dropKept(listener);
      listener.docs.clear();
      listener.ready = false;
    }
    listener.failed = false;
    listener.lastEventMs = this.nowMs();
    const docs = keepCopy ? new Map<string, any>() : listener.docs;
    const generation = ++listener.generation;
    let first = true;
    listener.unsubscribe = this.listen(
      listener.query,
      (changes) => {
        if (listener.generation !== generation) return;
        const shadow = this.shadow();
        for (const { type, id, data } of changes) {
          if (type === "removed") {
            docs.delete(id);
            continue;
          }
          const fresh = { ...data, uid: id };
          const copy = shadow ? docs.get(id) ?? listener.docs.get(id) : undefined;
          if (copy) {
            docs.set(id, keepSweepState(copy, fresh));
            this.shadowKept = true;
          } else {
            docs.set(id, fresh);
          }
        }
        if (first && keepCopy) {
          this.dropKept(listener);
          listener.docs = docs;
        }
        first = false;
        listener.ready = true;
        listener.lastEventMs = this.nowMs();
      },
      (error) => {
        if (listener.generation !== generation) return;
        logger.warn(`Sweeper listener for ${listener.query.label} failed: ${error}`);
        this.dropKept(listener);
        listener.failed = true;
        listener.ready = false;
        listener.docs.clear();
        listener.unsubscribe = undefined;
      }
    );
  }

  private dropKept(listener: Listener) {
    listener.unsubscribeKept?.();
    listener.unsubscribeKept = undefined;
  }
}
