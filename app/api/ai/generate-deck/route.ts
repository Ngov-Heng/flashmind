import { NextResponse } from "next/server";
import { requireAuth } from "@/lib/supabase-server";

export async function POST(req: Request) {
  try {
    await requireAuth();
    const { topic, count, language } = await req.json();

    if (!topic || typeof topic !== "string") {
      return NextResponse.json({ error: "Topic is required." }, { status: 400 });
    }

    const cardCount = Math.min(Number(count) || 10, 20);

    const prompt = `You are a flashcard expert. Generate exactly ${cardCount} flashcards about "${topic.slice(0, 200)}".
${language ? `The cards should be in ${language}.` : ""}

Respond ONLY with a valid JSON array, no markdown, no extra text:
[
  {
    "front": "question or term",
    "back": "answer or definition",
    "hint": "optional memory hint"
  }
]

Make the cards educational, clear, and progressively build knowledge about the topic.`;

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${process.env.GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0.7, maxOutputTokens: 2000 },
        }),
      }
    );

    const data = await res.json();
    const text = data.candidates?.[0]?.content?.parts?.[0]?.text ?? "";
    const clean = text.replace(/```json|```/g, "").trim();
    const cards = JSON.parse(clean);

    if (!Array.isArray(cards)) throw new Error("Invalid response");
    return NextResponse.json({ cards: cards.slice(0, 20) });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Generation failed. Try again." }, { status: 500 });
  }
}
