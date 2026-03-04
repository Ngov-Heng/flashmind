import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText } from "@/lib/sanitize";

export async function PATCH(req: Request, { params }: { params: { id: string } }) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const front = sanitizeText(body.front, 500);
    const back = sanitizeText(body.back, 1000);
    const hint = sanitizeText(body.hint, 200);
    if (!front || !back) return NextResponse.json({ error: "front and back required." }, { status: 400 });
    const { data, error } = await supabase.from("cards").update({ front, back, hint: hint||null }).eq("id", params.id).eq("user_id", session.user.id).select().single();
    if (error) throw error;
    return NextResponse.json(data);
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}

export async function DELETE(req: Request, { params }: { params: { id: string } }) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    await supabase.from("cards").delete().eq("id", params.id).eq("user_id", session.user.id);
    return NextResponse.json({ success: true });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
