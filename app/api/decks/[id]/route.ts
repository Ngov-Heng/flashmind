import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText, sanitizeColor } from "@/lib/sanitize";
import { revalidatePath } from "next/cache";

export async function PATCH(req: Request, { params }: { params: { id: string } }) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));

    const name = sanitizeText(body.name, 100);
    const description = sanitizeText(body.description, 500);
    const color = sanitizeColor(body.color);
    const emoji = typeof body.emoji === "string" ? body.emoji.slice(0, 10) : null;

    if (!name) return NextResponse.json({ error: "Name is required." }, { status: 400 });

    const { data, error } = await supabase.from("decks")
      .update({ name, description, color, emoji })
      .eq("id", params.id)
      .eq("user_id", session.user.id)
      .select().single();

    if (error) throw error;
    if (!data) return NextResponse.json({ error: "Not found" }, { status: 404 });

    // Force Next.js to regenerate these pages instantly
    revalidatePath("/dashboard");
    revalidatePath("/decks");
    revalidatePath(`/decks/${params.id}`);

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
    await supabase.from("decks").delete().eq("id", params.id).eq("user_id", session.user.id);

    revalidatePath("/dashboard");
    revalidatePath("/decks");

    return NextResponse.json({ success: true });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
