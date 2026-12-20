import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { threadId, workerData } from "worker_threads";
import { mayAct } from "../../../src/alerts/effects";
import { serveChecks } from "../../../src/alerts/sweeper/thread_pool";

if (workerData.failAtStart) throw new Error("cannot start");

// In flight, peak, then checks and threads
const shared = new Int32Array(workerData.shared);
const players: number = workerData.players;

serveChecks(async (subscriber: any, _context, keyTracking, effects) => {
  const n = Number(subscriber.uid.slice(1));
  const inFlight = Atomics.add(shared, 0, 1) + 1;
  let most = Atomics.load(shared, 1);
  while (inFlight > most && Atomics.compareExchange(shared, 1, most, inFlight) !== most) most = Atomics.load(shared, 1);
  Atomics.add(shared, 2 + n, 1);
  Atomics.store(shared, 2 + players + n, threadId);
  if (subscriber.crash) process.exit(1);
  if (subscriber.hang) await new Promise(() => undefined);
  if (subscriber.late) await new Promise((resolve) => setTimeout(resolve, workerData.lateMs));

  await new Promise((resolve) => setTimeout(resolve, workerData.latencyMs));
  if (keyTracking) keyTracking.responses++;
  effects?.onStats?.({ player_id: n });
  mayAct(effects, "send", "Alerts energy");
  mayAct(effects, "write", "players");
  effects?.onPlayerUpdate?.(subscriber.uid, {
    energyLastCheckFull: subscriber.mark instanceof Timestamp,
    knownEvents: FieldValue.delete(),
  });
  Atomics.sub(shared, 0, 1);
  return undefined;
});
