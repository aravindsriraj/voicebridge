import { getGenerativeModel, ResponseModality } from "firebase/ai";
import { toneProsody, voicePath, type Config, type Tone } from "./core";
import { ai } from "./firebase";

/**
 * Speaks the chosen sentence.
 * - Browser voice by default (word-by-word read-along via boundary events).
 * - Cloud voice (only if switched on and online): Gemini TTS speaking exactly the sentence — tone
 *   instructions get read aloud or change words (eval/README.md), so tone is applied here instead:
 *   speed via playbackRate and pitch via detune.
 * Any cloud failure or a 6 s wait falls back to the browser voice, so speech is never silent.
 */
let audioCtx: AudioContext | undefined;
let source: AudioBufferSourceNode | undefined;
let gen = 0; // bumped by each speak(): an older one that finishes late must not play or report

export function stopSpeaking(): void {
  speechSynthesis.cancel();
  source?.stop();
  source = undefined;
}

export async function speak(
  text: string,
  tone: Tone,
  cfg: Config,
  cloudVoiceOn: boolean,
  onWord?: (start: number, end: number) => void,
): Promise<"local" | "cloud" | "superseded"> {
  stopSpeaking();
  const mine = ++gen;
  // Create/resume audio inside the click that triggered speaking (browser autoplay rules).
  audioCtx ??= new AudioContext();
  void audioCtx.resume();
  const path = voicePath({ tone, hasPersonalVoice: false, cloudVoiceOn, online: navigator.onLine });
  if (path === "cloud") {
    const played = await speakCloud(text, tone, cfg, () => mine === gen);
    if (mine !== gen) return "superseded";
    if (played) return "cloud";
  }
  await speakLocal(text, tone, path !== "local", onWord);
  return mine === gen ? "local" : "superseded";
}

function speakLocal(text: string, tone: Tone, applyTone: boolean, onWord?: (s: number, e: number) => void) {
  return new Promise<void>((resolve) => {
    const u = new SpeechSynthesisUtterance(text);
    if (applyTone) {
      const p = toneProsody(tone);
      u.rate = p.rate;
      u.pitch = p.pitch;
    }
    u.onboundary = (e) => {
      if (e.name !== "word") return;
      const end = e.charLength ? e.charIndex + e.charLength : text.indexOf(" ", e.charIndex + 1);
      onWord?.(e.charIndex, end < 0 ? text.length : end);
    };
    u.onend = () => resolve();
    u.onerror = () => resolve();
    speechSynthesis.speak(u);
  });
}

async function speakCloud(text: string, tone: Tone, cfg: Config, current: () => boolean): Promise<boolean> {
  try {
    const model = getGenerativeModel(ai, {
      model: cfg.tts_model,
      generationConfig: {
        responseModalities: [ResponseModality.AUDIO],
        speechConfig: { voiceConfig: { prebuiltVoiceConfig: { voiceName: cfg.tts_voice } } },
      },
    });
    const timeout = new Promise<never>((_, reject) => setTimeout(() => reject(new Error("timeout")), 6000));
    const { response } = await Promise.race([model.generateContent(text), timeout]);
    const part = response.candidates?.[0]?.content.parts.find((p) => "inlineData" in p);
    const data = part && "inlineData" in part ? part.inlineData : undefined;
    if (!data || !audioCtx || !current()) return false;
    const pcmOrWav = Uint8Array.from(atob(data.data), (c) => c.charCodeAt(0));
    const bytes = data.mimeType.includes("wav") ? pcmOrWav : pcmToWav(pcmOrWav, data.mimeType);
    const buffer = await audioCtx.decodeAudioData(bytes.buffer.slice(0) as ArrayBuffer);
    if (!current()) return false;
    const src = audioCtx.createBufferSource();
    src.buffer = buffer;
    const p = toneProsody(tone);
    src.playbackRate.value = p.rate; // also shifts pitch by 1200·log2(rate) cents…
    src.detune.value = 1200 * (Math.log2(p.pitch) - Math.log2(p.rate)); // …so correct to the wanted pitch
    src.connect(audioCtx.destination);
    source = src;
    await new Promise<void>((resolve) => {
      src.onended = () => resolve();
      src.start();
    });
    return true;
  } catch {
    return false;
  }
}

/** Wraps raw 16-bit mono PCM (e.g. `audio/L16;rate=24000`) in a WAV header. */
function pcmToWav(pcm: Uint8Array, mimeType: string): Uint8Array {
  const rate = Number(/rate=(\d+)/.exec(mimeType)?.[1] ?? 24000);
  const out = new Uint8Array(44 + pcm.length);
  const v = new DataView(out.buffer);
  const ascii = (o: number, s: string) => [...s].forEach((c, i) => v.setUint8(o + i, c.charCodeAt(0)));
  ascii(0, "RIFF");
  v.setUint32(4, 36 + pcm.length, true);
  ascii(8, "WAVEfmt ");
  v.setUint32(16, 16, true);
  v.setUint16(20, 1, true);
  v.setUint16(22, 1, true);
  v.setUint32(24, rate, true);
  v.setUint32(28, rate * 2, true);
  v.setUint16(32, 2, true);
  v.setUint16(34, 16, true);
  ascii(36, "data");
  v.setUint32(40, pcm.length, true);
  out.set(pcm, 44);
  return out;
}
