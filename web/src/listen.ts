/**
 * Hears the other person — on-device only (Web Speech API with processLocally).
 * Browsers without on-device recognition get no Listen button: audio is never sent to a server.
 * Paused while Voicebridge speaks, so it never "hears" its own voice.
 */
type Availability = "available" | "downloadable" | "downloading" | "unavailable";

// The on-device Web Speech API is newer than the DOM typings.
type Recognition = {
  lang: string;
  continuous: boolean;
  interimResults: boolean;
  processLocally: boolean;
  start(): void;
  stop(): void;
  abort(): void;
  onresult: ((e: { resultIndex: number; results: ArrayLike<{ isFinal: boolean; 0: { transcript: string } }> }) => void) | null;
  onend: (() => void) | null;
  onerror: ((e: { error: string }) => void) | null;
};
type RecognitionClass = {
  new (): Recognition;
  available?: (o: { langs: string[]; processLocally: boolean }) => Promise<Availability>;
  install?: (o: { langs: string[]; processLocally: boolean }) => Promise<boolean>;
};
const SR = ((globalThis as Record<string, unknown>).SpeechRecognition ??
  (globalThis as Record<string, unknown>).webkitSpeechRecognition) as RecognitionClass | undefined;

/** First language (the browser's, then US English) that can be recognised on this device. */
export async function listenLanguage(): Promise<{ lang: string; state: Availability } | null> {
  if (!SR?.available) return null;
  for (const lang of [...new Set([navigator.language, "en-US"])]) {
    try {
      const state = await SR.available({ langs: [lang], processLocally: true });
      if (state !== "unavailable") return { lang, state };
    } catch {
      // try the next language
    }
  }
  return null;
}

export class Listener {
  isOn = false;
  private rec?: Recognition;
  private paused = false;

  constructor(
    private lang: string,
    private onPartial: (text: string) => void,
    private onUtterance: (text: string) => void,
    private onError: (message: string) => void,
  ) {}

  /** Call from a click: may download the language pack once (needs user activation). */
  async start(needsInstall: boolean): Promise<void> {
    if (!SR) return;
    if (needsInstall && SR.install) {
      const ok = await SR.install({ langs: [this.lang], processLocally: true }).catch(() => false);
      if (!ok) return this.onError("Listening couldn't be set up in this browser.");
    }
    this.isOn = true;
    this.paused = false;
    this.begin();
  }

  stop(): void {
    this.isOn = false;
    this.rec?.abort();
    this.rec = undefined;
    this.onPartial("");
  }

  pause(): void {
    if (!this.isOn) return;
    this.paused = true;
    this.rec?.abort();
    this.rec = undefined;
    this.onPartial("");
  }

  resume(): void {
    if (!this.isOn || !this.paused) return;
    this.paused = false;
    this.begin();
  }

  private begin(): void {
    const rec = new SR!();
    rec.lang = this.lang;
    rec.continuous = true;
    rec.interimResults = true;
    rec.processLocally = true; // never send audio to a server
    rec.onresult = (e) => {
      let partial = "";
      for (let i = e.resultIndex; i < e.results.length; i++) {
        const r = e.results[i];
        if (r.isFinal) {
          const text = r[0].transcript.trim();
          if (text) this.onUtterance(text);
        } else partial += r[0].transcript;
      }
      this.onPartial(partial.trim());
    };
    rec.onerror = (e) => {
      if (e.error === "not-allowed" || e.error === "service-not-allowed") {
        this.stop();
        this.onError("Allow the microphone for this site to hear the other person.");
      } else if (["audio-capture", "language-not-supported", "network"].includes(e.error)) {
        this.stop(); // restarting would loop on the same error
        this.onError(e.error === "audio-capture" ? "No microphone was found." : "Listening stopped: it isn't available on this device right now.");
      }
    };
    // Recognition ends on its own after silence; keep listening while switched on.
    rec.onend = () => {
      if (this.rec === rec && this.isOn && !this.paused) this.begin();
    };
    this.rec = rec;
    rec.start();
  }
}
