import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText } from "@/lib/sanitize";

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const deck_id = typeof body.deck_id === "string" ? body.deck_id.trim() : "";
    const rows: unknown[] = Array.isArray(body.rows) ? body.rows : [];
    if (!deck_id) return NextResponse.json({ error: "deck_id required." }, { status: 400 });
    if (rows.length === 0) return NextResponse.json({ error: "No rows provided." }, { status: 400 });
    if (rows.length > 500) return NextResponse.json({ error: "Max 500 rows per import." }, { status: 400 });
    const { data: deck } = await supabase.from("decks").select("id,card_count").eq("id", deck_id).eq("user_id", session.user.id).single();
    if (!deck) return NextResponse.json({ error: "Deck not found." }, { status: 404 });
    if ((deck.card_count ?? 0) + rows.length > 1000) return NextResponse.json({ error: "Would exceed 1000-card limit." }, { status: 400 });
    const cards = rows.map((row: any) => ({
      deck_id, user_id: session.user.id,
      front: sanitizeText(row.front ?? row[0], 500),
      back: sanitizeText(row.back ?? row[1], 1000),
      hint: sanitizeText(row.hint ?? row[2] ?? "", 200) || null,
    })).filter(c => c.front && c.back);
    if (cards.length === 0) return NextResponse.json({ error: "No valid rows found." }, { status: 400 });
    const { error } = await supabase.from("cards").insert(cards);
    if (error) throw error;
    return NextResponse.json({ imported: cards.length });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
