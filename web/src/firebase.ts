import { initializeApp } from "firebase/app";
import { initializeAppCheck, ReCaptchaEnterpriseProvider } from "firebase/app-check";
import { AgentPlatformBackend, getAI } from "firebase/ai";
import { fetchAndActivate, getRemoteConfig, getValue } from "firebase/remote-config";
import defaults from "../../shared/defaults.json";
import type { Config } from "./core";
import { firebaseConfig, RECAPTCHA_SITE_KEY } from "./firebase-config";

export const app = initializeApp(firebaseConfig);

// Dev: the SDK prints a debug token in the console; register it under App Check > Manage debug tokens.
if (import.meta.env.DEV) (self as { FIREBASE_APPCHECK_DEBUG_TOKEN?: boolean }).FIREBASE_APPCHECK_DEBUG_TOKEN = true;
if (import.meta.env.DEV || RECAPTCHA_SITE_KEY) {
  initializeAppCheck(app, {
    provider: new ReCaptchaEnterpriseProvider(RECAPTCHA_SITE_KEY),
    isTokenAutoRefreshEnabled: true,
  });
} else {
  console.warn("No Fraud Defense site key set: AI calls will be rejected by App Check.");
}

// Agent Platform (Vertex AI) provider: postpaid billing on the Blaze plan, global location.
// Limited-use App Check tokens: AI Logic has replay protection enforced, which rejects standard tokens.
export const ai = getAI(app, { backend: new AgentPlatformBackend(), useLimitedUseAppCheckTokens: true });

/** Remote Config over the bundled defaults; offline or failing fetch silently keeps defaults. */
export async function loadConfig(): Promise<Config> {
  // Dev only: `?local` uses the bundled prompts, to test changes before the Remote Config template is published.
  if (import.meta.env.DEV && new URLSearchParams(location.search).has("local")) return defaults as Config;
  const rc = getRemoteConfig(app);
  rc.defaultConfig = defaults;
  rc.settings.minimumFetchIntervalMillis = import.meta.env.DEV ? 0 : 3_600_000;
  rc.settings.fetchTimeoutMillis = 2000;
  // Never hold the first screen on the network: after 2 s start with what we have (fetched values
  // still activate for the next launch).
  await Promise.race([fetchAndActivate(rc).catch(() => false), new Promise((r) => setTimeout(r, 2000))]);
  const entries = Object.entries(defaults).map(([k, v]) => {
    const val = getValue(rc, k);
    return [k, typeof v === "number" ? val.asNumber() : typeof v === "boolean" ? val.asBoolean() : val.asString()];
  });
  return Object.fromEntries(entries) as Config;
}
