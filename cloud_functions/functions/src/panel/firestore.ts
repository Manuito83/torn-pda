import { Api } from "./google";

type Operator = "EQUAL" | "GREATER_THAN" | "GREATER_THAN_OR_EQUAL" | "LESS_THAN";
export type Where = [string, Operator, number | string | Date];

export interface Doc {
  id: string;
  data: Record<string, any>;
}

export interface Store {
  count(collection: string, where?: Where[], readTime?: Date): Promise<number>;
  find(collection: string, options?: { where?: Where[]; select?: string[]; limit?: number }): Promise<Doc[]>;
}

function encode(value: number | string | Date): object {
  if (value instanceof Date) return { timestampValue: value.toISOString() };
  return typeof value === "number" ? { integerValue: String(value) } : { stringValue: value };
}

export function decode(value: any): any {
  if ("integerValue" in value) return Number(value.integerValue);
  if ("doubleValue" in value) return Number(value.doubleValue);
  if ("timestampValue" in value) return Date.parse(value.timestampValue);
  if ("mapValue" in value) return fields(value.mapValue.fields);
  if ("arrayValue" in value) return (value.arrayValue.values ?? []).map(decode);
  return value.stringValue ?? value.booleanValue ?? null;
}

const fields = (raw: Record<string, any> = {}) =>
  Object.fromEntries(Object.entries(raw).map(([key, value]) => [key, decode(value)]));

function structured(collection: string, where: Where[] = []): Record<string, unknown> {
  const filters = where.map(([fieldPath, op, value]) =>
    ({ fieldFilter: { field: { fieldPath }, op, value: encode(value) } }));
  return {
    from: [{ collectionId: collection }],
    ...(filters.length ? { where: { compositeFilter: { op: "AND", filters } } } : {}),
  };
}

export function firestore(api: Api, project: string): Store {
  const documents = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
  return {
    count: async (collection, where, readTime) => {
      const [answer] = await api(`${documents}:runAggregationQuery`, {
        ...(readTime ? { readTime: readTime.toISOString() } : {}),
        structuredAggregationQuery: {
          structuredQuery: structured(collection, where), aggregations: [{ alias: "n", count: {} }],
        },
      });
      return Number(answer.result.aggregateFields.n.integerValue);
    },
    find: async (collection, options = {}) => {
      const answer = await api(`${documents}:runQuery`, {
        structuredQuery: {
          ...structured(collection, options.where),
          ...(options.select ? { select: { fields: options.select.map((fieldPath) => ({ fieldPath })) } } : {}),
          ...(options.limit ? { limit: options.limit } : {}),
        },
      });
      return answer.filter((found: any) => found.document).map(({ document }: any) =>
        ({ id: document.name.split("/").pop(), data: fields(document.fields) }));
    },
  };
}
