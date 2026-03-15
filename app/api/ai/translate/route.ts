import { NextResponse } from "next/server";
import { requireAuth } from "@/lib/supabase-server";

export async function POST(req: Request) {
  try {
    await requireAuth();
    const { word, targetLanguage } = await req.json();

    if (!word || typeof word !== "string") {
      return NextResponse.json({ error: "Word is required." }, { status: 400 });
    }

    const prompt = `You are a language expert. Translate the word or phrase "${word.slice(0, 200)}" to ${targetLanguage || "English"}.

Respond ONLY with a valid JSON object in this exact format, no markdown, no extra text:
{
  "word": "${word}",
  "translation": "the translation here",
  "pronunciation": "pronunciation guide here",
  "example": "an example sentence using the word",
  "example_translation": "translation of the example sentence",
  "part_of_speech": "noun/verb/adjective/etc"
}`;

    console.log("Gemini key exists:", !!process.env.GEMINI_API_KEY);
    console.log("Gemini key value:", process.env.GEMINI_API_KEY?.slice(0, 10));

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${process.env.GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0.3, maxOutputTokens: 500 },
        }),
      },
    );

    const data = await res.json();
    console.log("Gemini response:", JSON.stringify(data).slice(0, 500));

    const text = data.candidates?.[0]?.content?.parts?.[0]?.text ?? "";
    const clean = text.replace(/```json|```/g, "").trim();
    const result = JSON.parse(clean);
    return NextResponse.json(result);
  } catch (e: any) {
    console.log("Error:", String(e));
    if (e?.message === "Unauthorized")
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: String(e) }, { status: 500 });
  }
}
