import { Api } from "./google";

const CONFIG_URL = "https://firebaseremoteconfig.googleapis.com/v1/projects";

// Name, default, conditional; ids only counted
export async function stockFlags(api: Api, project: string) {
  const template = await api(`${CONFIG_URL}/${project}/remoteConfig`);
  const groups = Object.values<any>(template.parameterGroups ?? {}).map((group) => group.parameters);
  return Object.entries<any>(Object.assign({}, template.parameters, ...groups))
    .filter(([name]) => name.startsWith("foreign_stocks_"))
    .map(([name, parameter]) => {
      const value: string | null = parameter.defaultValue?.value ?? null;
      const shown = value !== null && name.endsWith("_ids") ? String(value.split(",").filter(Boolean).length) : value;
      return [name, shown, Object.keys(parameter.conditionalValues ?? {}).length > 0];
    })
    .sort(([a], [b]) => String(a).localeCompare(String(b)));
}
