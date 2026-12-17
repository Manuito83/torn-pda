const METADATA_URL = "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token";
const SCOPES = "https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/analytics.readonly";
const TIMEOUT_MS = 60000;

// GET, or POST with a body
export type Api = (url: string, body?: unknown) => Promise<any>;

// Default credentials, Analytics scope included
export function metadataToken(): () => Promise<string> {
  let pending: Promise<string> | undefined;
  return () => {
    pending = pending ?? fetch(`${METADATA_URL}?scopes=${SCOPES}`, {
      headers: { "Metadata-Flavor": "Google" },
      signal: AbortSignal.timeout(TIMEOUT_MS),
    }).then(async (response) => {
      if (!response.ok) throw new Error(`Metadata token: HTTP ${response.status}`);
      return ((await response.json()) as { access_token: string }).access_token;
    }).catch((error) => {
      pending = undefined;
      throw error;
    });
    return pending;
  };
}

export function googleApi(token: (url: string) => Promise<string>): Api {
  return async (url, body) => {
    const response = await fetch(url, {
      method: body === undefined ? "GET" : "POST",
      headers: { "Authorization": `Bearer ${await token(url)}`, "Content-Type": "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!response.ok) {
      const detail = (await response.text()).replace(/\s+/g, " ").slice(0, 200);
      throw new Error(`HTTP ${response.status} from ${new URL(url).host}: ${detail}`);
    }
    return response.json();
  };
}
