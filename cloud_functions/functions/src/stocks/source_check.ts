export const SOURCE_WINDOW_SEC = 600;
const RUN_EVERY_SEC = 180;
const ECHO_SEC = 60;
const GAP_EDGES = [180, SOURCE_WINDOW_SEC];
const QUANTITY_EDGES = [0, 10, 50, 200, 1000];
const PERCENT_EDGES = [0, 1, 5, 10, 25, 50];
const WORST_KEPT = 5;

export interface ProviderStock {
  id: number;
  name: string;
  quantity: number;
  cost: number;
}

export interface ProviderShop {
  update: number;
  stocks: ProviderStock[];
}

export interface Mismatch {
  country: string;
  id: number;
  name: string;
  quantity: [number, number];
  cost: [number, number];
  updated: [number, number];
}

// Quantity rows split by gap band
export interface Spread {
  compared: number;
  same: number;
  echo: number;
  only_first: number;
  only_second: number;
  gap: number[];
  quantity_abs: number[][];
  quantity_pct: number[][];
  cost_pct: number[];
  worst: Mismatch[];
}

export function newSpread(): Spread {
  const counts = (edges: number[]) => new Array(edges.length + 1).fill(0);
  return {
    compared: 0,
    same: 0,
    echo: 0,
    only_first: 0,
    only_second: 0,
    gap: new Array(GAP_EDGES.length).fill(0),
    quantity_abs: GAP_EDGES.map(() => counts(QUANTITY_EDGES)),
    quantity_pct: GAP_EDGES.map(() => counts(PERCENT_EDGES)),
    cost_pct: counts(PERCENT_EDGES),
    worst: [],
  };
}

function band(value: number, edges: number[]): number {
  const index = edges.findIndex((edge) => value <= edge);
  return index === -1 ? edges.length : index;
}

function percent([a, b]: [number, number]): number {
  const top = Math.max(a, b);
  return top === 0 ? 0 : (Math.abs(a - b) * 100) / top;
}

// Price first, then quantity
function worseFirst(a: Mismatch, b: Mismatch): number {
  return percent(b.cost) - percent(a.cost) ||
    Math.abs(b.quantity[0] - b.quantity[1]) - Math.abs(a.quantity[0] - a.quantity[1]);
}

export function addComparison(spread: Spread, country: string, first: ProviderStock, second: ProviderStock,
  updated: [number, number]): void {
  const gap = band(Math.abs(updated[0] - updated[1]), GAP_EDGES);
  const quantity: [number, number] = [first.quantity, second.quantity];
  const cost: [number, number] = [first.cost, second.cost];
  spread.compared++;
  spread.gap[gap]++;
  spread.quantity_abs[gap][band(Math.abs(quantity[0] - quantity[1]), QUANTITY_EDGES)]++;
  spread.quantity_pct[gap][band(percent(quantity), PERCENT_EDGES)]++;
  spread.cost_pct[band(percent(cost), PERCENT_EDGES)]++;
  if (quantity[0] === quantity[1] && cost[0] === cost[1]) {
    spread.same++;
    return;
  }
  spread.worst.push({ country, id: first.id, name: first.name, quantity, cost, updated });
  spread.worst.sort(worseFirst);
  spread.worst.splice(WORST_KEPT);
}

// Counted in the run after it
export function compareProviders(yata: Record<string, ProviderShop>, prometheus: Record<string, ProviderShop>,
  nowSec: number): Spread {
  const runStart = Math.floor(nowSec / RUN_EVERY_SEC) * RUN_EVERY_SEC;
  const spread = newSpread();
  for (const [country, first] of Object.entries(yata)) {
    const second = prometheus[country];
    if (!Array.isArray(first?.stocks) || !Array.isArray(second?.stocks)) continue;
    const newer = Math.max(first.update, second.update);
    if (newer < runStart - RUN_EVERY_SEC || newer >= runStart) continue;
    if (Math.abs(first.update - second.update) > SOURCE_WINDOW_SEC) continue;

    // Same PDA visit sent to both
    const echo = Math.abs(first.update - second.update) <= ECHO_SEC;
    const others = new Map(second.stocks.map((stock) => [stock.id, stock]));
    for (const stock of first.stocks) {
      const other = others.get(stock.id);
      if (!other) spread.only_first++;
      else if (echo) spread.echo++;
      else addComparison(spread, country, stock, other, [first.update, second.update]);
      others.delete(stock.id);
    }
    spread.only_second += others.size;
  }
  return spread;
}
