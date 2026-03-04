import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText, sanitizeColor } from "@/lib/sanitize";

export async function GET() {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const { data, error } = await supabase.from("decks").select("*").eq("user_id", session.user.id).order("updated_at", { ascending: false });
    if (error) throw error;
    return NextResponse.json(data);
  } catch { return NextResponse.json({ error: "Unauthorized" }, { status: 401 }); }
}

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const name = sanitizeText(body.name, 100);
    const description = sanitizeText(body.description, 500);
    const color = sanitizeColor(body.color);
    if (!name) return NextResponse.json({ error: "Name is required." }, { status: 400 });
    const { count } = await supabase.from("decks").select("id", { count: "exact", head: true }).eq("user_id", session.user.id);
    if ((count ?? 0) >= 50) return NextResponse.json({ error: "Deck limit (50) reached." }, { status: 400 });
    const { data, error } = await supabase.from("decks").insert({ user_id: session.user.id, name, description, color }).select().single();
    if (error) throw error;
    return NextResponse.json(data, { status: 201 });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
