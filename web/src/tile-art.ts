// Picture tiles drawn by Gemini (Nano Banana) through Firebase AI Logic. Cloud only: on-device models can't make images.
// Used once per personal tile (with the user's consent) and by make-tiles.html to draw the built-in set.

export type ImageData = { mimeType: string; data: string };
type Response = { candidates?: { content?: { parts?: { text?: string; inlineData?: ImageData }[] } }[] };

/** The first image in a response; null when the model answered with text only or was blocked. */
export function tileImageFrom(response: Response): ImageData | null {
  for (const part of response.candidates?.[0]?.content?.parts ?? []) {
    if (part.inlineData?.mimeType.startsWith("image/")) return part.inlineData;
  }
  return null;
}

/** Draws one square tile in the shared style; with a photo, redraws the photo's subject in that style. */
export async function makeTileImage(label: string, style: string, model: string, photo?: ImageData): Promise<ImageData> {
  const [{ getGenerativeModel, ResponseModality }, { ai }] = await Promise.all([import("firebase/ai"), import("./firebase")]);
  const m = getGenerativeModel(ai, {
    model,
    generationConfig: { responseModalities: [ResponseModality.IMAGE], imageConfig: { aspectRatio: "1:1" } },
  } as Parameters<typeof getGenerativeModel>[1]);
  const prompt = style + label;
  const { response } = await m.generateContent(
    photo ? [`Redraw the main subject of this photo as follows. ${prompt}`, { type: "inlineData" as const, inlineData: photo }] : prompt,
  );
  const image = tileImageFrom(response as Response);
  if (!image) throw new Error("no-image");
  return image;
}
