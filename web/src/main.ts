import "./style.css";
import { loadConfig } from "./firebase";
import { mountApp } from "./app";
import { mountEval } from "./eval";

const root = document.querySelector<HTMLElement>("#app")!;
const route = async () => {
  const cfg = await loadConfig();
  if (location.hash === "#eval") mountEval(root, cfg);
  else await mountApp(root, cfg);
};
window.addEventListener("hashchange", route);
void route();
