# Fix mobile UI issues
Write-Host "Fixing mobile UI..." -ForegroundColor Cyan

# ── Fix FlashCard text overflow ──────────────────────────────────
Set-Content "components\FlashCard.tsx" @'
"use client";
import { useState, useEffect } from "react";
import type { Card } from "@/types";
import { Lightbulb } from "lucide-react";

interface Props { card: Card; onFlip?: (flipped: boolean) => void; }

export default function FlashCard({ card, onFlip }: Props) {
  const [flipped, setFlipped] = useState(false);
  const [showHint, setShowHint] = useState(false);
  useEffect(() => { setFlipped(false); setShowHint(false); }, [card.id]);
  const handleFlip = () => { const next = !flipped; setFlipped(next); onFlip?.(next); };

  return (
    <div className="w-full">
      <div
        className="perspective w-full cursor-pointer"
        style={{ height: "340px" }}
        onClick={handleFlip}
      >
        <div className={`card-inner w-full h-full ${flipped ? "flipped" : ""}`}>

          {/* Front */}
          <div className="card-face bg-white dark:bg-slate-800 border-2 border-gray-200 dark:border-slate-700 shadow-sm overflow-hidden">
            <div className="w-full h-full flex flex-col items-center justify-center p-6 relative overflow-y-auto">
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-3">Question</p>
              <p className="text-lg font-semibold text-gray-900 dark:text-white leading-relaxed text-center break-words w-full">
                {card.front}
              </p>
              {card.hint && !showHint && (
                <button
                  onClick={e => { e.stopPropagation(); setShowHint(true); }}
                  className="mt-4 flex items-center gap-1.5 text-sm text-amber-600 hover:text-amber-700"
                >
                  <Lightbulb size={15} /> Show hint
                </button>
              )}
              {showHint && card.hint && (
                <p className="mt-3 text-sm text-amber-600 italic text-center break-words w-full">💡 {card.hint}</p>
              )}
              <p className="absolute bottom-3 text-xs text-gray-400 left-0 right-0 text-center">
                Tap to reveal
              </p>
            </div>
          </div>

          {/* Back */}
          <div className="card-face card-back bg-indigo-50 dark:bg-indigo-900/20 border-2 border-indigo-200 dark:border-indigo-800 shadow-sm overflow-hidden">
            <div className="w-full h-full flex flex-col items-center justify-center p-6 overflow-y-auto">
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-3">Answer</p>
              <p className="text-lg text-gray-900 dark:text-white leading-relaxed text-center break-words w-full">
                {card.back}
              </p>
            </div>
          </div>

        </div>
      </div>
      <p className="text-center text-xs text-gray-400 mt-2 md:block hidden">Press Space to flip</p>
    </div>
  );
}
'@

# ── Fix Deck Detail page buttons layout ──────────────────────────
Set-Content -LiteralPath "app\decks\[id]\page.tsx" @'
"use client";
import { useEffect, useState, useCallback } from "react";
import { useParams, useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import ImportCSV from "@/components/ImportCSV";
import { createClient } from "@/lib/supabase-browser";
import type { Deck, Card } from "@/types";
import { Plus, Pencil, Trash2, BookOpen, Download, Upload } from "lucide-react";

export default function DeckDetailPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [deck, setDeck] = useState<Deck | null>(null);
  const [cards, setCards] = useState<Card[]>([]);
  const [loading, setLoading] = useState(true);
  const [showAddCard, setShowAddCard] = useState(false);
  const [showImport, setShowImport] = useState(false);
  const [front, setFront] = useState(""); const [back, setBack] = useState(""); const [hint, setHint] = useState("");
  const [adding, setAdding] = useState(false); const [error, setError] = useState("");

  const fetchData = useCallback(async () => {
    const supabase = createClient();
    const [deckRes, cardsRes] = await Promise.all([
      supabase.from("decks").select("*").eq("id", id).single(),
      supabase.from("cards").select("*").eq("deck_id", id).order("created_at", { ascending: false }),
    ]);
    if (deckRes.error) { router.push("/decks"); return; }
    setDeck(deckRes.data); setCards(cardsRes.data ?? []); setLoading(false);
  }, [id, router]);

  useEffect(() => { fetchData(); }, [fetchData]);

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
      <main className="max-w-4xl mx-auto px-4 py-6">

        {/* Deck header */}
        <div className="mb-6">
          {/* Top row: color + name */}
          <div className="flex items-center gap-3 mb-4">
            <div className="w-12 h-12 rounded-xl flex-shrink-0" style={{ backgroundColor: deck?.color }}/>
            <div>
              <h1 className="text-xl font-bold text-gray-900 dark:text-white leading-tight">{deck?.name}</h1>
              {deck?.description && <p className="text-gray-500 text-sm mt-0.5 line-clamp-1">{deck.description}</p>}
              <p className="text-gray-400 text-xs mt-0.5">{cards.length} cards</p>
            </div>
          </div>

          {/* Action buttons - responsive grid */}
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
            <button
              onClick={() => router.push(`/decks/${id}/study`)}
              className="flex items-center justify-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95"
            >
              <BookOpen size={16}/> Study
            </button>
            <button
              onClick={() => router.push(`/decks/${id}/edit`)}
              className="flex items-center justify-center gap-2 bg-white dark:bg-slate-800 hover:bg-gray-50 dark:hover:bg-slate-700 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2.5 rounded-xl transition active:scale-95"
            >
              <Pencil size={16}/> Edit
            </button>
            <button
              onClick={() => setShowImport(true)}
              className="flex items-center justify-center gap-2 bg-white dark:bg-slate-800 hover:bg-gray-50 dark:hover:bg-slate-700 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2.5 rounded-xl transition active:scale-95"
            >
              <Upload size={16}/> Import
            </button>
            <button
              onClick={exportCSV}
              className="flex items-center justify-center gap-2 bg-white dark:bg-slate-800 hover:bg-gray-50 dark:hover:bg-slate-700 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2.5 rounded-xl transition active:scale-95"
            >
              <Download size={16}/> Export
            </button>
          </div>
        </div>

        {/* Add card */}
        <div className="mb-6">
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
                  <label className="block text-xs font-medium text-gray-600 dark:text-slate-400 mb-1">Hint (optional)</label>
                  <input value={hint} onChange={e => setHint(e.target.value.slice(0,200))}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none"
                    placeholder="Memory hint..."/>
                </div>
                <div className="flex gap-2 justify-end pt-1">
                  <button type="button" onClick={() => setShowAddCard(false)}
                    className="px-4 py-2 text-sm text-gray-600 dark:text-slate-400 hover:bg-gray-100 dark:hover:bg-slate-700 rounded-lg transition">
                    Cancel
                  </button>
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

        {/* Import modal */}
        {showImport && <ImportCSV deckId={id} onClose={() => setShowImport(false)} onImported={fetchData}/>}

        {/* Cards list */}
        {cards.length === 0 ? (
          <div className="text-center py-12 text-gray-500 dark:text-slate-400">
            No cards yet. Add your first one above!
          </div>
        ) : (
          <div className="space-y-3">
            {cards.map(card => (
              <div key={card.id} className="bg-white dark:bg-slate-800 rounded-xl border border-gray-200 dark:border-slate-700 p-4 group hover:shadow-sm transition">
                <div className="flex items-start gap-3">
                  <div className="flex-1 min-w-0">
                    <p className="text-xs font-medium text-gray-400 dark:text-slate-500 mb-0.5">Front</p>
                    <p className="text-gray-900 dark:text-white text-sm mb-2 break-words">{card.front}</p>
                    <p className="text-xs font-medium text-gray-400 dark:text-slate-500 mb-0.5">Back</p>
                    <p className="text-gray-600 dark:text-slate-300 text-sm break-words">{card.back}</p>
                  </div>
                  <div className="flex flex-col items-center gap-2 flex-shrink-0">
                    <span className="text-xs text-gray-400">
                      {card.total_reviews > 0 ? `${Math.round((card.correct_reviews/card.total_reviews)*100)}%` : "New"}
                    </span>
                    <button onClick={() => deleteCard(card.id)}
                      className="p-1.5 rounded-lg hover:bg-red-50 dark:hover:bg-red-900/20 text-gray-400 hover:text-red-500 transition">
                      <Trash2 size={15}/>
                    </button>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </main>
    </div>
  );
}
'@

Write-Host ""
Write-Host "✅ Mobile UI fixed!" -ForegroundColor Green
Write-Host ""
Write-Host "What was fixed:" -ForegroundColor Yellow
Write-Host "  - Card text no longer overflows on mobile" -ForegroundColor White
Write-Host "  - Buttons are now in a clean 2x2 grid on mobile" -ForegroundColor White
Write-Host "  - Card list shows front/back stacked (better on small screens)" -ForegroundColor White
Write-Host ""
Write-Host "Now run: git add . && git commit -m 'fix: mobile UI improvements' && git push" -ForegroundColor Cyan