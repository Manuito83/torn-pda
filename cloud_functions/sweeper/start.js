const fs = require("fs");
const path = require("path");

const METADATA = `http://${process.env.GCE_METADATA_HOST || "metadata.google.internal"}/computeMetadata/v1`;
const SECRET_MANAGER = "https://secretmanager.googleapis.com/v1";
const SECRETS = { "sweeper-torn-key": "torn_key.js", "sweeper-apns-key": "apns_key.js" };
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

async function writeKeys() {
  const flavor = { "Metadata-Flavor": "Google" };
  const project = (await (await getOk(`${METADATA}/project/project-id`, flavor, "project id")).text()).trim();
  const token = (await getJson(`${METADATA}/instance/service-accounts/default/token`, flavor, "token")).access_token;
  if (!project || !token) throw new Error("metadata server gave no project or token");

  const contents = {};
  for (const [secret, file] of Object.entries(SECRETS)) {
    const url = `${SECRET_MANAGER}/projects/${project}/secrets/${secret}/versions/latest:access`;
    const body = await getJson(url, { Authorization: `Bearer ${token}` }, `secret ${secret}`);
    if (!body.payload || !body.payload.data) throw new Error(`secret ${secret}: empty payload`);
    contents[file] = Buffer.from(body.payload.data, "base64");
  }
  // Write only after both secrets read
  const dir = path.join(__dirname, "key");
  for (const [file, data] of Object.entries(contents)) {
    fs.writeFileSync(path.join(dir, file), data, { mode: 0o600 });
  }
}

writeKeys().then(
  () => require("./lib/alerts/sweeper/main.js"),
  (e) => {
    console.error(`Sweeper start failed, keys not loaded: ${e.message}`);
    process.exit(1);
  },
);
