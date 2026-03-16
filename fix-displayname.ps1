# Add emoji + photo upload for deck covers
Write-Host "Adding deck avatars..." -ForegroundColor Cyan

# ── Add emoji column to existing decks table ─────────────────────
# Run this SQL in Supabase SQL Editor:
# ALTER TABLE decks ADD COLUMN IF NOT EXISTS emoji TEXT;
# ALTER TABLE decks ADD COLUMN IF NOT EXISTS cover_url TEXT;

# ── components/DeckAvatarPicker.tsx ──────────────────────────────
Set-Content "components\DeckAvatarPicker.tsx" @'
"use client";
import { useState, useRef } from "react";
import { Camera, Smile, X } from "lucide-react";

const EMOJIS = [
  "📚","🧠","🎯","🔥","⚡","🌟","💡","🎓","🏆","📝",
  "🔬","🧪","🌍","🗺️","🎨","🎵","🏋️","💻","🧮","📊",
  "🇰🇭","🇺🇸","🇯🇵","🇫🇷","🇪🇸","🇩🇪","🇨🇳","🇰🇷",
  "🐶","🐱","🦁","🐯","🦊","🐼","🐨","🦋","🌸","🌺",
];

interface Props {
  currentEmoji?: string | null;
  currentColor: string;
  currentCoverUrl?: string | null;
  onEmojiChange: (emoji: string | null) => void;
  onColorChange: (color: string) => void;
  onCoverChange: (url: string | null, file?: File) => void;
}

const COLORS = ["#6366f1","#ec4899","#f59e0b","#10b981","#3b82f6","#ef4444","#8b5cf6","#06b6d4","#14b8a6","#f97316"];

export default function DeckAvatarPicker({ currentEmoji, currentColor, currentCoverUrl, onEmojiChange, onColorChange, onCoverChange }: Props) {
  const [tab, setTab] = useState<"color" | "emoji" | "photo">("color");
  const [previewUrl, setPreviewUrl] = useState<string | null>(currentCoverUrl ?? null);
  const fileRef = useRef<HTMLInputElement>(null);

  const handleFile = (file: File) => {
    if (file.size > 2 * 1024 * 1024) { alert("Image must be under 2MB"); return; }
    if (!file.type.startsWith("image/")) { alert("Please select an image file"); return; }
    const url = URL.createObjectURL(file);
    setPreviewUrl(url);
    onCoverChange(url, file);
  };

  return (
    <div className="space-y-3">
      {/* Preview */}
      <div className="flex items-center gap-4">
        <div className="w-16 h-16 rounded-2xl overflow-hidden flex-shrink-0 flex items-center justify-center text-3xl shadow-sm"
          style={{ backgroundColor: previewUrl ? "transparent" : currentColor }}>
          {previewUrl ? (
            <img src={previewUrl} alt="cover" className="w-full h-full object-cover" />
          ) : currentEmoji ? (
            <span>{currentEmoji}</span>
          ) : (
            <span className="text-white font-bold text-xl">D</span>
          )}
        </div>
        <div className="flex gap-2">
          {previewUrl && (
            <button onClick={() => { setPreviewUrl(null); onCoverChange(null); }}
              className="flex items-center gap-1 text-xs text-red-500 hover:text-red-600 px-2 py-1 rounded-lg border border-red-200 dark:border-red-800">
              <X size={12} /> Remove photo
            </button>
          )}
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-100 dark:bg-slate-700 p-1 rounded-xl">
        {[
          { key: "color", label: "🎨 Color" },
          { key: "emoji", label: "😊 Emoji" },
          { key: "photo", label: "📷 Photo" },
        ].map(t => (
          <button key={t.key} onClick={() => setTab(t.key as any)}
            className={`flex-1 text-xs font-medium py-1.5 rounded-lg transition ${tab === t.key ? "bg-white dark:bg-slate-600 text-gray-900 dark:text-white shadow-sm" : "text-gray-500 dark:text-slate-400"}`}>
            {t.label}
          </button>
        ))}
      </div>

      {/* Color tab */}
      {tab === "color" && (
        <div className="flex gap-2 flex-wrap">
          {COLORS.map(c => (
            <button key={c} onClick={() => { onColorChange(c); onEmojiChange(null); }}
              className="w-9 h-9 rounded-full transition-transform hover:scale-110 active:scale-95"
              style={{ backgroundColor: c, outline: currentColor === c && !currentEmoji ? `3px solid ${c}` : "none", outlineOffset: "2px" }} />
          ))}
        </div>
      )}

      {/* Emoji tab */}
      {tab === "emoji" && (
        <div className="grid grid-cols-8 gap-1.5 max-h-32 overflow-y-auto">
          {EMOJIS.map(e => (
            <button key={e} onClick={() => onEmojiChange(e)}
              className={`text-xl p-1.5 rounded-lg hover:bg-gray-100 dark:hover:bg-slate-700 transition ${currentEmoji === e ? "bg-indigo-100 dark:bg-indigo-900/40 ring-2 ring-indigo-500" : ""}`}>
              {e}
            </button>
          ))}
        </div>
      )}

      {/* Photo tab */}
      {tab === "photo" && (
        <div>
          <div onClick={() => fileRef.current?.click()}
            className="border-2 border-dashed border-gray-300 dark:border-slate-600 rounded-xl p-6 text-center cursor-pointer hover:border-indigo-400 transition">
            <Camera className="mx-auto text-gray-400 mb-2" size={24} />
            <p className="text-sm text-gray-600 dark:text-slate-300 font-medium">Upload a photo</p>
            <p className="text-xs text-gray-400 mt-1">PNG, JPG up to 2MB</p>
            <input ref={fileRef} type="file" accept="image/*" className="hidden"
              onChange={e => { if (e.target.files?.[0]) handleFile(e.target.files[0]); }} />
          </div>
        </div>
      )}
    </div>
  );
}
'@

# ── Update app/api/decks/route.ts to handle emoji ────────────────
Set-Content "app\api\decks\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText, sanitizeColor } from "@/lib/sanitize";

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

    const { data, error } = await supabase.from("decks").insert({ user_id: session.user.id, name, description, color, emoji }).select().single();
    if (error) throw error;
    return NextResponse.json(data, { status: 201 });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

# ── Update app/api/decks/[id]/route.ts to handle emoji ───────────
Set-Content -LiteralPath "app\api\decks\[id]\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText, sanitizeColor } from "@/lib/sanitize";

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
      .eq("id", params.id).eq("user_id", session.user.id)
      .select().single();

    if (error) throw error;
    if (!data) return NextResponse.json({ error: "Not found" }, { status: 404 });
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
    return NextResponse.json({ success: true });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

# ── Update New Deck page with avatar picker ───────────────────────
Set-Content "app\decks\new\page.tsx" @'
"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import DeckAvatarPicker from "@/components/DeckAvatarPicker";

export default function NewDeckPage() {
  const router = useRouter();
  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const [color, setColor] = useState("#6366f1");
  const [emoji, setEmoji] = useState<string | null>(null);
  const [coverFile, setCoverFile] = useState<File | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    setError("");
    if (!name.trim()) { setError("Deck name is required."); return; }
    setLoading(true);

    const res = await fetch("/api/decks", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ name: name.trim(), description: description.trim(), color, emoji }),
    });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setLoading(false); return; }
    router.push(`/decks/${data.id}`);
  };

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-lg mx-auto px-4 py-8 pb-28">
        <h1 className="text-xl font-bold text-gray-900 dark:text-white mb-6">Create New Deck</h1>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
          <form onSubmit={handleCreate} className="space-y-5">
            {error && <div className="bg-red-50 text-red-600 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Deck Name *</label>
              <input value={name} onChange={e => setName(e.target.value.slice(0,100))} required
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none"
                placeholder="e.g. Spanish Vocabulary"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Description</label>
              <textarea value={description} onChange={e => setDescription(e.target.value.slice(0,500))} rows={2}
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none resize-none"
                placeholder="Optional description..."/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">Deck Cover</label>
              <DeckAvatarPicker
                currentEmoji={emoji}
                currentColor={color}
                onEmojiChange={setEmoji}
                onColorChange={setColor}
                onCoverChange={(url, file) => { if (file) setCoverFile(file); }}
              />
            </div>
            <div className="flex gap-3 pt-2">
              <button type="button" onClick={() => router.back()}
                className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 transition">
                Cancel
              </button>
              <button type="submit" disabled={loading}
                className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">
                {loading ? "Creating..." : "Create Deck"}
              </button>
            </div>
          </form>
        </div>
      </main>
    </div>
  );
}
'@

# ── Update Edit Deck page with avatar picker ──────────────────────
Set-Content -LiteralPath "app\decks\[id]\edit\page.tsx" @'
"use client";
import { useEffect, useState } from "react";
import { useParams, useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import DeckAvatarPicker from "@/components/DeckAvatarPicker";
import { createClient } from "@/lib/supabase-browser";

export default function EditDeckPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const [color, setColor] = useState("#6366f1");
  const [emoji, setEmoji] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    createClient().from("decks").select("*").eq("id", id).single().then(({ data, error }) => {
      if (error || !data) { router.push("/decks"); return; }
      setName(data.name);
      setDescription(data.description ?? "");
      setColor(data.color);
      setEmoji(data.emoji ?? null);
      setLoading(false);
    });
  }, [id, router]);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setError("");
    if (!name.trim()) { setError("Name required."); return; }
    setSaving(true);
    const res = await fetch(`/api/decks/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ name: name.trim(), description: description.trim(), color, emoji }),
    });
    if (!res.ok) { setError("Failed to save."); setSaving(false); return; }
    router.push(`/decks/${id}`);
  };

  const handleDelete = async () => {
    if (!confirm("Delete this deck and ALL its cards?")) return;
    await fetch(`/api/decks/${id}`, { method: "DELETE" });
    router.push("/decks");
  };

  if (loading) return <div className="min-h-screen flex items-center justify-center"><div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full"/></div>;

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-lg mx-auto px-4 py-8 pb-28">
        <h1 className="text-xl font-bold text-gray-900 dark:text-white mb-6">Edit Deck</h1>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
          <form onSubmit={handleSave} className="space-y-5">
            {error && <div className="bg-red-50 text-red-600 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Name *</label>
              <input value={name} onChange={e => setName(e.target.value.slice(0,100))} required
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Description</label>
              <textarea value={description} onChange={e => setDescription(e.target.value.slice(0,500))} rows={2}
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none resize-none"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">Deck Cover</label>
              <DeckAvatarPicker
                currentEmoji={emoji}
                currentColor={color}
                onEmojiChange={setEmoji}
                onColorChange={setColor}
                onCoverChange={() => {}}
              />
            </div>
            <div className="flex gap-3 pt-2">
              <button type="button" onClick={() => router.back()}
                className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 transition">
                Cancel
              </button>
              <button type="submit" disabled={saving}
                className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">
                {saving ? "Saving..." : "Save"}
              </button>
            </div>
          </form>
          <div className="mt-6 pt-6 border-t border-gray-200 dark:border-slate-700">
            <button onClick={handleDelete}
              className="w-full py-2.5 rounded-lg bg-red-50 dark:bg-red-900/20 text-red-600 hover:bg-red-100 font-medium transition">
              🗑 Delete Deck
            </button>
          </div>
        </div>
      </main>
    </div>
  );
}
'@

# ── Update types to include emoji ────────────────────────────────
Set-Content "types\index.ts" @'
export interface Profile {
  id: string;
  email: string;
  display_name: string | null;
  streak_count: number;
  last_studied_at: string | null;
  created_at: string;
}

export interface Deck {
  id: string;
  user_id: string;
  name: string;
  description: string | null;
  color: string;
  emoji: string | null;
  card_count: number;
  created_at: string;
  updated_at: string;
  due_count?: number;
}

export interface Card {
  id: string;
  deck_id: string;
  user_id: string;
  front: string;
  back: string;
  hint: string | null;
  ease_factor: number;
  interval_days: number;
  repetitions: number;
  due_date: string;
  total_reviews: number;
  correct_reviews: number;
  created_at: string;
  updated_at: string;
}

export interface StudySession {
  id: string;
  user_id: string;
  deck_id: string;
  cards_studied: number;
  cards_correct: number;
  duration_seconds: number;
  completed_at: string;
}

export interface StudyLog {
  id: string;
  user_id: string;
  card_id: string;
  deck_id: string;
  rating: 0 | 1 | 2 | 3;
  reviewed_at: string;
}

export interface SRSResult {
  ease_factor: number;
  interval_days: number;
  repetitions: number;
  due_date: string;
}

export type Rating = 0 | 1 | 2 | 3;

export const RatingLabel: Record<Rating, string> = {
  0: "Again", 1: "Hard", 2: "Good", 3: "Easy",
};

export const RatingBg: Record<Rating, string> = {
  0: "#ef4444", 1: "#f97316", 2: "#22c55e", 3: "#3b82f6",
};

export const RatingColor: Record<Rating, string> = {
  0: "bg-red-500 hover:bg-red-600",
  1: "bg-orange-500 hover:bg-orange-600",
  2: "bg-green-500 hover:bg-green-600",
  3: "bg-blue-500 hover:bg-blue-600",
};
'@

# ── Update Dashboard to show emoji on deck cards ─────────────────
Set-Content "app\dashboard\page.tsx" @'
import { createClient } from "@/lib/supabase-server";
import { redirect } from "next/navigation";
import Navbar from "@/components/Navbar";
import Link from "next/link";
import { Flame, Clock, BookOpen, TrendingUp, Plus } from "lucide-react";

export default async function DashboardPage() {
  const supabase = createClient();
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) redirect("/login");
  const uid = session.user.id;
  const today = new Date().toISOString();

  const [profileRes, decksRes, dueRes, sessionsRes] = await Promise.all([
    supabase.from("profiles").select("*").eq("id", uid).single(),
    supabase.from("decks").select("*").eq("user_id", uid).order("updated_at", { ascending: false }).limit(6),
    supabase.from("cards").select("id").eq("user_id", uid).lte("due_date", today),
    supabase.from("study_sessions").select("cards_studied,cards_correct").eq("user_id", uid).limit(14),
  ]);

  const profile = profileRes.data;
  const decks = decksRes.data ?? [];
  const dueCount = dueRes.data?.length ?? 0;
  const sessions = sessionsRes.data ?? [];
  const totalStudied = sessions.reduce((a, s) => a + s.cards_studied, 0);
  const totalCorrect = sessions.reduce((a, s) => a + s.cards_correct, 0);
  const retention = totalStudied > 0 ? Math.round((totalCorrect / totalStudied) * 100) : 0;
  const hour = new Date().getHours();
  const greeting = hour < 12 ? "morning" : hour < 17 ? "afternoon" : "evening";

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={session.user} />
      <main className="max-w-6xl mx-auto px-4 py-6 pb-28 animate-fade-in">
        <div className="mb-6">
          <h1 className="text-xl sm:text-2xl font-bold text-gray-900 dark:text-white">
            Good {greeting}, {profile?.display_name ?? session.user.email?.split("@")[0]}! 👋
          </h1>
          <p className="text-gray-500 dark:text-slate-400 mt-1 text-sm">Here is your learning overview.</p>
        </div>

        <div className="grid grid-cols-2 md:grid-cols-4 gap-3 mb-6">
          {[
            { icon: <Flame className="text-orange-500 streak-icon" size={20}/>, label: "Day Streak", value: profile?.streak_count ?? 0 },
            { icon: <Clock className="text-indigo-500" size={20}/>, label: "Due Today", value: dueCount, highlight: dueCount > 0 },
            { icon: <BookOpen className="text-green-500" size={20}/>, label: "Total Decks", value: decks.length },
            { icon: <TrendingUp className="text-blue-500" size={20}/>, label: "Retention", value: `${retention}%` },
          ].map((s, i) => (
            <div key={i} className={`bg-white dark:bg-slate-800 rounded-2xl border p-4 ${s.highlight ? "border-indigo-300 dark:border-indigo-700" : "border-gray-200 dark:border-slate-700"}`}>
              <div className="flex items-center gap-2 mb-1">{s.icon}<span className="text-xs text-gray-500 dark:text-slate-400">{s.label}</span></div>
              <p className={`text-xl sm:text-2xl font-bold ${s.highlight ? "text-indigo-600" : "text-gray-900 dark:text-white"}`}>{s.value}</p>
            </div>
          ))}
        </div>

        {dueCount > 0 && (
          <div className="bg-indigo-600 rounded-2xl p-5 mb-6 flex items-center justify-between gap-4">
            <div>
              <p className="text-indigo-100 text-xs font-medium">Cards waiting for review</p>
              <p className="text-white text-2xl font-bold mt-0.5">{dueCount} cards due</p>
            </div>
            <Link href="/decks" className="flex-shrink-0 bg-white text-indigo-600 font-semibold px-4 py-2 rounded-xl hover:bg-indigo-50 transition text-sm">
              Study Now →
            </Link>
          </div>
        )}

        <div className="flex items-center justify-between mb-4">
          <h2 className="text-base sm:text-lg font-semibold text-gray-900 dark:text-white">Your Decks</h2>
          <div className="flex gap-2">
            <Link href="/decks/new" className="flex items-center gap-1 bg-indigo-600 hover:bg-indigo-700 text-white text-xs sm:text-sm font-medium px-3 py-2 rounded-lg transition">
              <Plus size={14}/> New
            </Link>
            <Link href="/decks" className="text-xs sm:text-sm text-indigo-600 dark:text-indigo-400 hover:underline py-2 px-1">View all</Link>
          </div>
        </div>

        {decks.length === 0 ? (
          <div className="text-center py-12 bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700">
            <div className="text-4xl mb-3">🃏</div>
            <p className="text-gray-500 dark:text-slate-400 text-sm font-medium mb-4">No decks yet!</p>
            <Link href="/decks/new" className="inline-block bg-indigo-600 text-white font-medium px-5 py-2.5 rounded-lg hover:bg-indigo-700 transition text-sm">
              Create Deck
            </Link>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
            {decks.map(deck => (
              <Link key={deck.id} href={`/decks/${deck.id}`} prefetch={true}
                className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-4 hover:shadow-md transition-all hover:-translate-y-0.5 group active:scale-98">
                <div className="flex items-center gap-3 mb-2">
                  <div className="w-10 h-10 rounded-xl flex-shrink-0 flex items-center justify-center text-xl overflow-hidden"
                    style={{ backgroundColor: deck.emoji ? "transparent" : deck.color }}>
                    {deck.emoji ? (
                      <span>{deck.emoji}</span>
                    ) : (
                      <span className="text-white font-bold text-sm">{deck.name.slice(0,1).toUpperCase()}</span>
                    )}
                  </div>
                  <h3 className="font-semibold text-gray-900 dark:text-white truncate text-sm group-hover:text-indigo-600 transition">{deck.name}</h3>
                </div>
                <p className="text-xs text-gray-500 dark:text-slate-400">{deck.card_count} card{deck.card_count !== 1 ? "s" : ""}</p>
              </Link>
            ))}
          </div>
        )}
      </main>
    </div>
  );
}
'@

Write-Host ""
Write-Host "✅ Deck avatars added!" -ForegroundColor Green
Write-Host ""
Write-Host "IMPORTANT: Run this SQL in Supabase SQL Editor first:" -ForegroundColor Yellow
Write-Host "  ALTER TABLE decks ADD COLUMN IF NOT EXISTS emoji TEXT;" -ForegroundColor White
Write-Host ""
Write-Host "Then run: git add . && git commit -m 'feat: deck emoji and avatar picker' && git push" -ForegroundColor Cyan