# Fix emoji display on deck page + instant dashboard update
Write-Host "Fixing emoji display..." -ForegroundColor Cyan

# ── Fix Edit Deck page to refresh dashboard after save ───────────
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
    // Refresh server components so dashboard + deck page update instantly
    router.refresh();
    router.push(`/decks/${id}`);
  };

  const handleDelete = async () => {
    if (!confirm("Delete this deck and ALL its cards?")) return;
    await fetch(`/api/decks/${id}`, { method: "DELETE" });
    router.refresh();
    router.push("/decks");
  };

  if (loading) return (
    <div className="min-h-screen flex items-center justify-center">
      <div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full"/>
    </div>
  );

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

# ── Fix deck [id] page to show emoji in header ───────────────────
Set-Content -LiteralPath "app\decks\[id]\page.tsx" @'
"use client";
import { useEffect, useState, useCallback } from "react";
import { useParams, useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import ImportCSV from "@/components/ImportCSV";
import AITranslator from "@/components/AITranslator";
import AIDeckGenerator from "@/components/AIDeckGenerator";
import { createClient } from "@/lib/supabase-browser";
import type { Deck, Card } from "@/types";
import { Plus, Pencil, Trash2, BookOpen, Download, Upload, Sparkles, Languages, Clock } from "lucide-react";

function formatDue(iso: string): { label: string; color: string } {
  const now = new Date();
  const due = new Date(iso);
  const diff = Math.floor((due.getTime() - now.getTime()) / 86400000);
  if (diff < 0) return { label: "Due now", color: "text-red-500" };
  if (diff === 0) return { label: "Due today", color: "text-orange-500" };
  if (diff === 1) return { label: "Due tomorrow", color: "text-yellow-500" };
  if (diff <= 7) return { label: `Due in ${diff} days`, color: "text-blue-500" };
  return { label: `Due ${due.toLocaleDateString("en-US", { month: "short", day: "numeric" })}`, color: "text-gray-400" };
}

export default function DeckDetailPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [deck, setDeck] = useState<Deck | null>(null);
  const [cards, setCards] = useState<Card[]>([]);
  const [loading, setLoading] = useState(true);
  const [showAddCard, setShowAddCard] = useState(false);
  const [showImport, setShowImport] = useState(false);
  const [showTranslator, setShowTranslator] = useState(false);
  const [showGenerator, setShowGenerator] = useState(false);
  const [front, setFront] = useState(""); const [back, setBack] = useState(""); const [hint, setHint] = useState("");
  const [adding, setAdding] = useState(false); const [error, setError] = useState("");
  const [generatingHint, setGeneratingHint] = useState(false);

  const fetchData = useCallback(async () => {
    const supabase = createClient();
    const [deckRes, cardsRes] = await Promise.all([
      supabase.from("decks").select("*").eq("id", id).single(),
      supabase.from("cards").select("*").eq("deck_id", id).order("due_date", { ascending: true }),
    ]);
    if (deckRes.error) { router.push("/decks"); return; }
    setDeck(deckRes.data); setCards(cardsRes.data ?? []); setLoading(false);
  }, [id, router]);

  useEffect(() => { fetchData(); }, [fetchData]);

  const generateHint = async () => {
    if (!front.trim() || !back.trim()) { setError("Enter front and back first."); return; }
    setGeneratingHint(true);
    const res = await fetch("/api/ai/hint", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ front: front.trim(), back: back.trim() }),
    });
    const data = await res.json();
    if (res.ok && data.hint) setHint(data.hint);
    setGeneratingHint(false);
  };

  const addCard = async (e: React.FormEvent) => {
    e.preventDefault(); setError("");
    if (!front.trim() || !back.trim()) { setError("Front and back are required."); return; }
    setAdding(true);
    const res = await fetch("/api/cards", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ deck_id: id, front: front.trim(), back: back.trim(), hint: hint.trim() })
    });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setAdding(false); return; }
    setCards(prev => [data, ...prev]); setFront(""); setBack(""); setHint(""); setShowAddCard(false); setAdding(false);
  };

  const deleteCard = async (cardId: string) => {
    if (!confirm("Delete this card?")) return;
    await fetch(`/api/cards/${cardId}`, { method: "DELETE" });
    setCards(prev => prev.filter(c => c.id !== cardId));
  };

  const exportCSV = () => {
    const rows = [["Front","Back","Hint"], ...cards.map(c => [c.front, c.back, c.hint ?? ""])];
    const csv = rows.map(r => r.map(cell => `"${cell.replace(/"/g,'""')}"`).join(",")).join("\n");
    const a = Object.assign(document.createElement("a"), {
      href: URL.createObjectURL(new Blob([csv], { type: "text/csv" })),
      download: `${deck?.name ?? "deck"}.csv`
    });
    a.click();
  };

  if (loading) return (
    <div className="min-h-screen flex items-center justify-center">
      <div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full"/>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-4xl mx-auto px-4 py-6 pb-28">
        {/* Header */}
        <div className="mb-5">
          <div className="flex items-center gap-3 mb-4">
            {/* Deck avatar — shows emoji, color, or first letter */}
            <div
              className="w-14 h-14 rounded-2xl flex-shrink-0 flex items-center justify-center text-3xl shadow-sm overflow-hidden"
              style={{ backgroundColor: deck?.emoji ? deck.color : deck?.color }}
            >
              {deck?.emoji ? (
                <span>{deck.emoji}</span>
              ) : (
                <span className="text-white font-bold text-xl">
                  {deck?.name?.slice(0,1).toUpperCase()}
                </span>
              )}
            </div>
            <div className="flex-1 min-w-0">
              <h1 className="text-xl font-bold text-gray-900 dark:text-white truncate">{deck?.name}</h1>
              {deck?.description && <p className="text-gray-500 text-sm mt-0.5 line-clamp-1">{deck.description}</p>}
              <p className="text-gray-400 text-xs mt-0.5">{cards.length} cards</p>
            </div>
          </div>

          {/* Action buttons */}
          <div className="grid grid-cols-2 sm:grid-cols-3 gap-2 mb-2">
            <button onClick={() => router.push(`/decks/${id}/study`)}
              className="flex items-center justify-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95">
              <BookOpen size={16}/> Study
            </button>
            <button onClick={() => setShowGenerator(true)}
              className="flex items-center justify-center gap-2 bg-purple-600 hover:bg-purple-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95">
              <Sparkles size={16}/> AI Generate
            </button>
            <button onClick={() => setShowTranslator(true)}
              className="flex items-center justify-center gap-2 bg-emerald-600 hover:bg-emerald-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95 col-span-2 sm:col-span-1">
              <Languages size={16}/> AI Translate
            </button>
          </div>
          <div className="grid grid-cols-3 gap-2">
            <button onClick={() => router.push(`/decks/${id}/edit`)}
              className="flex items-center justify-center gap-1.5 bg-white dark:bg-slate-800 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-xl transition active:scale-95">
              <Pencil size={14}/> Edit
            </button>
            <button onClick={() => setShowImport(true)}
              className="flex items-center justify-center gap-1.5 bg-white dark:bg-slate-800 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-xl transition active:scale-95">
              <Upload size={14}/> Import
            </button>
            <button onClick={exportCSV}
              className="flex items-center justify-center gap-1.5 bg-white dark:bg-slate-800 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-xl transition active:scale-95">
              <Download size={14}/> Export
            </button>
          </div>
        </div>

        {/* Add card */}
        <div className="mb-5">
          {showAddCard ? (
            <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5">
              <h3 className="font-semibold text-gray-900 dark:text-white mb-4">Add New Card</h3>
              <form onSubmit={addCard} className="space-y-3">
                {error && <div className="text-red-600 text-sm bg-red-50 dark:bg-red-900/20 px-3 py-2 rounded-lg">{error}</div>}
                <div>
                  <label className="block text-xs font-medium text-gray-600 dark:text-slate-400 mb-1">Front *</label>
                  <textarea value={front} onChange={e => setFront(e.target.value.slice(0,500))} rows={3}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none resize-none"
                    placeholder="Question or term..."/>
                </div>
                <div>
                  <label className="block text-xs font-medium text-gray-600 dark:text-slate-400 mb-1">Back *</label>
                  <textarea value={back} onChange={e => setBack(e.target.value.slice(0,1000))} rows={3}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none resize-none"
                    placeholder="Answer or definition..."/>
                </div>
                <div>
                  <div className="flex items-center justify-between mb-1">
                    <label className="block text-xs font-medium text-gray-600 dark:text-slate-400">Hint (optional)</label>
                    <button type="button" onClick={generateHint} disabled={generatingHint}
                      className="flex items-center gap-1 text-xs text-purple-600 hover:text-purple-700 disabled:opacity-50">
                      <Sparkles size={12}/> {generatingHint ? "Generating..." : "AI Hint"}
                    </button>
                  </div>
                  <input value={hint} onChange={e => setHint(e.target.value.slice(0,200))}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none"
                    placeholder="Memory hint..."/>
                </div>
                <div className="flex gap-2 justify-end pt-1">
                  <button type="button" onClick={() => setShowAddCard(false)}
                    className="px-4 py-2 text-sm text-gray-600 dark:text-slate-400 hover:bg-gray-100 dark:hover:bg-slate-700 rounded-lg transition">Cancel</button>
                  <button type="submit" disabled={adding}
                    className="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white text-sm font-medium rounded-lg transition">
                    {adding ? "Adding..." : "Add Card"}
                  </button>
                </div>
              </form>
            </div>
          ) : (
            <button onClick={() => setShowAddCard(true)}
              className="flex items-center justify-center gap-2 w-full py-3 border-2 border-dashed border-gray-300 dark:border-slate-600 rounded-xl text-gray-500 dark:text-slate-400 hover:border-indigo-400 hover:text-indigo-500 transition active:scale-95">
              <Plus size={18}/> Add a card
            </button>
          )}
        </div>

        {/* Modals */}
        {showImport && <ImportCSV deckId={id} onClose={() => setShowImport(false)} onImported={fetchData}/>}
        {showTranslator && <AITranslator deckId={id} onClose={() => setShowTranslator(false)} onAdded={fetchData}/>}
        {showGenerator && <AIDeckGenerator deckId={id} onClose={() => setShowGenerator(false)} onAdded={fetchData}/>}

        {/* Cards list */}
        {cards.length === 0 ? (
          <div className="text-center py-12 text-gray-500 dark:text-slate-400">
            No cards yet. Add your first one above or use AI!
          </div>
        ) : (
          <div className="space-y-2">
            {cards.map(card => {
              const due = formatDue(card.due_date);
              return (
                <div key={card.id} className="bg-white dark:bg-slate-800 rounded-xl border border-gray-200 dark:border-slate-700 p-4 group hover:shadow-sm transition">
                  <div className="flex items-start gap-3">
                    <div className="flex-1 min-w-0">
                      <p className="text-sm font-medium text-gray-900 dark:text-white break-words mb-1">{card.front}</p>
                      <p className="text-xs text-gray-500 dark:text-slate-400 break-words mb-2">{card.back}</p>
                      <div className="flex items-center gap-1.5">
                        <Clock size={11} className={due.color} />
                        <span className={`text-xs font-medium ${due.color}`}>{due.label}</span>
                        {card.total_reviews > 0 && (
                          <span className="text-xs text-gray-400 ml-2">
                            · {Math.round((card.correct_reviews / card.total_reviews) * 100)}% correct
                          </span>
                        )}
                        {card.total_reviews === 0 && (
                          <span className="text-xs text-gray-400 ml-2">· New</span>
                        )}
                      </div>
                    </div>
                    <button onClick={() => deleteCard(card.id)}
                      className="flex-shrink-0 p-1.5 rounded-lg opacity-0 group-hover:opacity-100 hover:bg-red-50 dark:hover:bg-red-900/20 text-gray-400 hover:text-red-500 transition">
                      <Trash2 size={15}/>
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </main>
    </div>
  );
}
'@

Write-Host ""
Write-Host "✅ Emoji display fixed!" -ForegroundColor Green
Write-Host ""
Write-Host "What was fixed:" -ForegroundColor Yellow
Write-Host "  - Deck detail page now shows emoji in header" -ForegroundColor White
Write-Host "  - After saving edit, router.refresh() updates dashboard instantly" -ForegroundColor White
Write-Host "  - No more full page refresh needed" -ForegroundColor White
Write-Host ""
Write-Host "Run: git add . && git commit -m 'fix: emoji shows on deck page, instant dashboard update' && git push" -ForegroundColor Cyan