import { loadConfig } from "./firebase";
import { mountEval } from "./eval";

// Temporary: eval-only page. Task 9 replaces this with the full app (eval moves to #eval).
loadConfig().then((cfg) => mountEval(document.querySelector<HTMLElement>("#app")!, cfg));
