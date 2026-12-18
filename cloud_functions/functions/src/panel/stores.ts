import { Analytics, is } from "./analytics";

const APP_ID = "1510138514";
const COUNTRIES = 30;

async function rating(country: string, fetcher: typeof fetch): Promise<[string, number, number] | null> {
  const response = await fetcher(`https://itunes.apple.com/lookup?id=${APP_ID}&country=${country}`,
    { signal: AbortSignal.timeout(20000) });
  if (!response.ok) throw new Error(`App Store ${country}: HTTP ${response.status}`);
  const app = ((await response.json()) as { results: any[] }).results[0];
  return app?.userRatingCount ? [country, app.averageUserRating, app.userRatingCount] : null;
}

// Country, rating, votes; where iOS users are
export async function appStore(ga: Analytics, fetcher: typeof fetch = fetch) {
  const used = await ga.report({
    dimensions: ["countryId"], metrics: ["activeUsers"], from: "28daysAgo", top: COUNTRIES,
    filter: is("platform", "iOS"),
  });
  const countries = used.map((row) => row.d[0].toLowerCase()).filter((code) => /^[a-z]{2}$/.test(code));
  // A failing country only drops itself
  const answers = await Promise.allSettled(countries.map((country) => rating(country, fetcher)));
  if (answers.every((answer) => answer.status === "rejected")) throw new Error("No App Store country answered");
  return answers.flatMap((answer) => answer.status === "fulfilled" && answer.value ? [answer.value] : []);
}
