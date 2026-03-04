import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText } from "@/lib/sanitize";

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const deck_id = typeof body.deck_id === "string" ? body.deck_id.trim() : "";
    const front = sanitizeText(body.front, 500);
    const back = sanitizeText(body.back, 1000);
    const hint = sanitizeText(body.hint, 200);
    if (!deck_id || !front || !back) return NextResponse.json({ error: "deck_id, front and back are required." }, { status: 400 });
    const { data: deck } = await supabase.from("decks").select("id").eq("id", deck_id).eq("user_id", session.user.id).single();
    if (!deck) return NextResponse.json({ error: "Deck not found." }, { status: 404 });
    const { count } = await supabase.from("cards").select("id", { count: "exact", head: true }).eq("deck_id", deck_id);
    if ((count ?? 0) >= 1000) return NextResponse.json({ error: "Card limit (1000) reached." }, { status: 400 });
    const { data, error } = await supabase.from("cards").insert({ deck_id, user_id: session.user.id, front, back, hint: hint||null }).select().single();
    if (error) throw error;
    return NextResponse.json(data, { status: 201 });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
