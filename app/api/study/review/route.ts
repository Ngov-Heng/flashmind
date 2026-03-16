import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { calculateSRS } from "@/lib/srs";
import type { Rating } from "@/types";

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));

    // Handle session save
    if (body.session === true) {
      await supabase.from("study_sessions").insert({
        user_id: session.user.id,
        deck_id: body.deck_id,
        cards_studied: Number(body.cards_studied) || 0,
        cards_correct: Number(body.cards_correct) || 0,
        duration_seconds: Number(body.duration) || 0,
      });
      return NextResponse.json({ success: true });
    }

    const card_id = typeof body.card_id === "string" ? body.card_id.trim() : "";
    const deck_id = typeof body.deck_id === "string" ? body.deck_id.trim() : "";
    const rating = Number(body.rating) as Rating;

    if (!card_id || !deck_id || ![0,1,2,3].includes(rating)) {
      return NextResponse.json({ error: "Invalid payload." }, { status: 400 });
    }

    const { data: card, error: cardErr } = await supabase
      .from("cards").select("*").eq("id", card_id).eq("user_id", session.user.id).single();
    if (cardErr || !card) return NextResponse.json({ error: "Card not found." }, { status: 404 });

    const srs = calculateSRS(rating, card.ease_factor, card.interval_days, card.repetitions);
    const isCorrect = rating >= 2;

    await Promise.all([
      supabase.from("cards").update({
        ease_factor: srs.ease_factor,
        interval_days: srs.interval_days,
        repetitions: srs.repetitions,
        due_date: srs.due_date,
        total_reviews: card.total_reviews + 1,
        correct_reviews: card.correct_reviews + (isCorrect ? 1 : 0),
      }).eq("id", card_id).eq("user_id", session.user.id),
      supabase.from("study_logs").insert({
        user_id: session.user.id, card_id, deck_id, rating,
      }),
    ]);

    return NextResponse.json({ ...srs, is_correct: isCorrect });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
