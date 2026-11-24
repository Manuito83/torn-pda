import { readFileSync } from "fs";
import { parentPort, workerData } from "worker_threads";

const { checker, data, entry, args } = workerData;
require(checker);
const run = (globalThis as any)[entry](new Uint8Array(readFileSync(data)));
// Same port as the answer, keeps order
parentPort?.postMessage({ loaded: true });
try {
  parentPort?.postMessage(run(...args));
} catch (e) {
  parentPort?.postMessage(JSON.stringify({ error: `${e}` }));
}
