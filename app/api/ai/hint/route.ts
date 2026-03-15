import { NextResponse } from "next/server";
import { requireAuth } from "@/lib/supabase-server";

export async function POST(req: Request) {
  try {
    await requireAuth();
    const { front, back } = await req.json();

    if (!front || !back) {
      return NextResponse.json({ error: "Front and back are required." }, { status: 400 });
    }

    const prompt = `Create a short, clever memory hint (max 15 words) to help remember this flashcard:
Front: "${front.slice(0, 200)}"
Back: "${back.slice(0, 200)}"

Respond ONLY with the hint text, nothing else. No quotes, no explanation.`;

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${process.env.GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0.8, maxOutputTokens: 100 },
        }),
      }
    );

    const data = await res.json();
    const hint = data.candidates?.[0]?.content?.parts?.[0]?.text?.trim() ?? "";
    return NextResponse.json({ hint });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Hint generation failed." }, { status: 500 });
  }
}
