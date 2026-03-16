# Fix dashboard instant update using revalidatePath
Write-Host "Fixing dashboard refresh..." -ForegroundColor Cyan

# ── Update PATCH deck API to revalidate dashboard ────────────────
Set-Content -LiteralPath "app\api\decks\[id]\route.ts" @'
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
'@

# ── Also revalidate on deck CREATE ───────────────────────────────
Set-Content "app\api\decks\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText, sanitizeColor } from "@/lib/sanitize";
import { revalidatePath } from "next/cache";

const DECK_LIMIT = 50;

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
    const emoji = typeof body.emoji === "string" ? body.emoji.slice(0, 10) : null;

    if (!name) return NextResponse.json({ error: "Name is required." }, { status: 400 });

    const { count } = await supabase.from("decks").select("id", { count: "exact", head: true }).eq("user_id", session.user.id);
    if ((count ?? 0) >= DECK_LIMIT) return NextResponse.json({ error: `Deck limit (${DECK_LIMIT}) reached.` }, { status: 400 });

    const { data, error } = await supabase.from("decks")
      .insert({ user_id: session.user.id, name, description, color, emoji })
      .select().single();

    if (error) throw error;

    revalidatePath("/dashboard");
    revalidatePath("/decks");

    return NextResponse.json(data, { status: 201 });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

Write-Host ""
Write-Host "✅ Dashboard instant refresh fixed!" -ForegroundColor Green
Write-Host ""
Write-Host "How it works:" -ForegroundColor Yellow
Write-Host "  - revalidatePath() tells Next.js to regenerate the page on server" -ForegroundColor White
Write-Host "  - Dashboard updates instantly when you save/create/delete a deck" -ForegroundColor White
Write-Host "  - No manual reload needed ever again!" -ForegroundColor White
Write-Host ""
Write-Host "Run: git add . && git commit -m 'fix: instant dashboard update with revalidatePath' && git push" -ForegroundColor Cyan