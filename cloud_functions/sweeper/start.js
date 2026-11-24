const METADATA = `http://${process.env.GCE_METADATA_HOST || "metadata.google.internal"}/computeMetadata/v1`;
const SECRET_MANAGER = "https://secretmanager.googleapis.com/v1";
const SECRETS = ["TORN_KEY", "TORN_API_EXTRA", "APNS_KEY"];
const WAIT_MS = 10000;

async function getOk(url, headers, what) {
  const res = await fetch(url, { headers, signal: AbortSignal.timeout(WAIT_MS) }).catch((e) => {
    throw new Error(`${what}: ${(e.cause && e.cause.message) || e.message}`);
  });
  if (!res.ok) {
    throw new Error(`${what}: HTTP ${res.status} ${(await res.text()).slice(0, 200)}`);
  }
  return res;
}

async function getJson(url, headers, what) {
  const res = await getOk(url, headers, what);
  try {
    return await res.json();
  } catch {
    throw new Error(`${what}: response is not JSON`);
  }
}

async function loadSecrets() {
  const flavor = { "Metadata-Flavor": "Google" };
  const project = (await (await getOk(`${METADATA}/project/project-id`, flavor, "project id")).text()).trim();
  const token = (await getJson(`${METADATA}/instance/service-accounts/default/token`, flavor, "token")).access_token;
  if (!project || !token) throw new Error("metadata server gave no project or token");

  const values = {};
  for (const secret of SECRETS) {
    const url = `${SECRET_MANAGER}/projects/${project}/secrets/${secret}/versions/latest:access`;
    const body = await getJson(url, { Authorization: `Bearer ${token}` }, `secret ${secret}`);
    const value = body.payload && body.payload.data && Buffer.from(body.payload.data, "base64").toString("utf8");
    if (!value) throw new Error(`secret ${secret}: empty payload`);
    values[secret] = value;
  }
  // Threads copy process.env when they start
  Object.assign(process.env, values);
}

loadSecrets().then(
  () => require("./lib/alerts/sweeper/main.js"),
  (e) => {
    console.error(`Sweeper start failed, secrets not loaded: ${e.message}`);
    process.exit(1);
  },
);
