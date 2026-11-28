import evalSet from "../../shared/eval.json";
import EXAMPLE_BANK from "../../shared/examples.json";

/** Tool items need on-device tools (iPhone only). */
const webCount = evalSet.items.filter((i) => i.style !== "tool").length;
/** Personal items run twice: without and with their learned pairs ("sounds like me"). */
type Learned = { typed: string; chosen: string };
import { buildPrompt, buildReplyPrompt, hitAtK, summarizeEval, understandHit, type Config, type Profile } from "./core";
import { initOnDevice, makeGenerate, makeUnderstand, onDeviceAvailability } from "./ai";
import { suggest } from "./suggest";

type Row = { item: (typeof evalSet.items)[number]; variant?: "with" | "without"; options: string[]; hit: boolean; ms: number; source: string; error?: string };

// Candidate cloud models to compare (Firebase AI Logic featured text models, Nov 2026).
const CLOUD_MODELS = ["gemini-3.5-flash-lite", "gemini-3.8-flash"];
const sleep = (ms: number) => new Promise((res) => setTimeout(res, ms));

const esc = (s: string) => s.replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`);

/** Hidden evaluation screen: runs shared/eval.json through the real model and scores it. */
export function mountEval(root: HTMLElement, cfg: Config): void {
  root.innerHTML = `<main class="eval">
    <p><a href="#">Back to Voicebridge</a></p>
    <h1>Evaluation</h1>
    <p class="muted">Runs the shared test set (${webCount} items, 20 of them held out from tuning) through the real model and scores whether the intended sentence is in the top 3.</p>
    <p id="ev-status">Checking on-device model…</p>
    <div class="eval-controls"><label class="switch"><input type="checkbox" id="ev-cloud"> <span>Allow cloud fallback</span></label>
    <label class="switch"><input type="checkbox" id="ev-structured"${cfg.structured_output ? " checked" : ""}> <span>Structured output (JSON)</span></label>
    <label>Cloud model <select id="ev-model">${CLOUD_MODELS.map((m) => `<option${m === cfg.cloud_model ? " selected" : ""}>${m}</option>`).join("")}</select></label>
    <button class="pill" id="ev-run">Run eval (${webCount} items)</button>
    <button class="secondary" id="ev-copy" disabled>Copy JSON</button></div>
    <div id="ev-summary"></div>
    <table><thead><tr><th>#</th><th>Typed</th><th>Expected</th><th>Top 3</th><th>Hit</th><th>ms</th><th>Source</th></tr></thead>
    <tbody id="ev-rows"></tbody></table></main>`;
  const $ = <T extends HTMLElement>(id: string) => root.querySelector<T>(`#${id}`)!;
  const status = $("ev-status");
  onDeviceAvailability().then((a) => (status.textContent = `On-device model: ${a}`));

  let rows: Row[] = [];
  $("ev-run").addEventListener("click", async () => {
    const cloud = $<HTMLInputElement>("ev-cloud").checked;
    rows = [];
    $("ev-rows").innerHTML = "";
    $<HTMLButtonElement>("ev-copy").disabled = true;
    try {
      await initOnDevice(cfg, (pct) => (status.textContent = `Downloading on-device model: ${pct}%`));
      status.textContent = "On-device model ready.";
    } catch (e) {
      status.textContent = `On-device model not ready: ${e instanceof Error ? e.message : e}`;
    }
    const model = $<HTMLSelectElement>("ev-model").value;
    const structured = $<HTMLInputElement>("ev-structured").checked;
    const run = { ...cfg, cloud_model: model, structured_output: structured };
    const generate = makeGenerate(cloud, run);
    const understand = makeUnderstand(cloud, run);
    type Run = { item: Row["item"]; i: number; variant?: "with" | "without" };
    const runs = evalSet.items.flatMap((item, i): Run[] =>
      item.style === "tool" // iPhone-only (on-device tools)
        ? []
        : item.style === "personal"
          ? [{ item, i, variant: "without" }, { item, i, variant: "with" }]
          : [{ item, i }],
    );
    for (const { item, i, variant } of runs) {
      if (item.style === "understand") {
        // Help me understand: the must-have words ("physio, Thursday, 3") all among the key words.
        const t0 = performance.now();
        const u = await understand(item.partner).catch((e) => ({ error: String(e) }) as const);
        const ok = u && !("error" in u) ? u : null;
        const row: Row = { item, options: ok ? [ok.words.join(", "), ok.simple] : [], hit: !!ok && understandHit(ok.words, item.expected),
          ms: Math.round(performance.now() - t0), source: ok?.source ?? "error", error: u && "error" in u ? u.error : undefined };
        rows.push(row);
        $("ev-rows").insertAdjacentHTML("beforeend", `<tr><td>${i + 1}</td><td>${esc(item.partner)}</td><td>${esc(item.expected)}</td>
          <td>${esc(row.options.join(" | ") || (row.error ?? "").slice(0, 120))}</td><td>${row.hit ? "✓" : ""}</td><td>${row.ms}</td><td>${row.source}</td></tr>`);
        continue;
      }
      const learned = variant === "with" ? ((item as { learned?: Learned[] }).learned ?? []) : [];
      const input = { typed: item.typed, partner: item.partner, turns: [], profile: evalSet.profile as Profile, phrases: [], learned, bank: EXAMPLE_BANK };
      // Reply items: nothing typed, answer what the other person said.
      const prompt = item.style === "reply" ? buildReplyPrompt(input, run) : buildPrompt(input, run);
      let r = await suggest(generate, input, run, undefined, prompt);
      // Rate-limited (429): wait and retry, up to twice.
      for (let tries = 0; tries < 2 && r.error?.includes("429"); tries++) {
        status.textContent = `Rate limited on item ${i + 1}; retrying in 20 s…`;
        await sleep(20_000);
        r = await suggest(generate, input, run, undefined, prompt);
      }
      const options = r.options.filter((o) => !o.literal).map((o) => o.text);
      const row: Row = { item, variant, options, hit: hitAtK(options, item.expected, 3), ms: r.ms, source: r.source, error: r.error };
      rows.push(row);
      $("ev-rows").insertAdjacentHTML(
        "beforeend",
        `<tr><td>${i + 1}${variant ? ` (${variant})` : ""}</td><td>${esc(item.typed)}</td><td>${esc(item.expected)}</td>
         <td title="${esc(row.error ?? "")}">${esc(options.join(" | ") || (row.error ?? "").slice(0, 120))}</td><td>${row.hit ? "✓" : ""}</td><td>${row.ms}</td><td>${row.source}</td></tr>`,
      );
    }
    // Held-out items are never used to tune the prompt; scored separately.
    const isHoldout = (r: Row) => (r.item as { set?: string }).set === "holdout";
    const summary = (style: string, variant?: "with" | "without") =>
      summarizeEval(
        rows
          .filter((r) => r.variant === variant)
          .filter((r) => (style === "holdout" ? isHoldout(r) : !isHoldout(r) && r.item.style === style))
          .map((r) => ({ hit: r.hit, ms: r.ms, source: r.source, typedKeys: [...r.item.typed].length, expected: r.item.expected })),
      );
    status.textContent = `Done: ${model}`;
    const s = { cloudAllowed: cloud, model, structured, short: summary("short"), initials: summary("initials"), holdout: summary("holdout"), reply: summary("reply"), personalWithout: summary("personal", "without"), personalWith: summary("personal", "with"), understand: summary("understand") };
    $("ev-summary").innerHTML = `<pre>${esc(JSON.stringify(s, null, 2))}</pre>`;
    const copy = $<HTMLButtonElement>("ev-copy");
    copy.disabled = false;
    copy.onclick = () => navigator.clipboard.writeText(JSON.stringify({ ...s, rows }, null, 2));
  });
}
