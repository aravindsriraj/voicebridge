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
window.addEventListener("hashchange", () => location.reload()); // a clean mount: no doubled listeners or mic
void route();
