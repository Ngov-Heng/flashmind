# Fix stats + add next review date
Write-Host "Fixing stats and next review date..." -ForegroundColor Cyan

# ── Fix API to save study sessions properly ──────────────────────
Set-Content "app\api\study\review\route.ts" @'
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
'@

# ── Fix StudySession to save session on complete ─────────────────
Set-Content "components\StudySession.tsx" @'
"use client";
import { useState, useEffect, useCallback, useRef } from "react";
import type { Card, Rating } from "@/types";
import { RatingLabel, RatingBg } from "@/types";
import FlashCard from "./FlashCard";
import SwipeCard from "./SwipeCard";

interface Props {
  cards: Card[];
  deckId: string;
  onComplete: (stats: { studied: number; correct: number }) => void;
}

export default function StudySession({ cards, deckId, onComplete }: Props) {
  const [queue] = useState<Card[]>([...cards]);
  const [current, setCurrent] = useState(0);
  const [flipped, setFlipped] = useState(false);
  const [studied, setStudied] = useState(0);
  const [correct, setCorrect] = useState(0);
  const startTime = useRef(Date.now());
  const currentCard = queue[current];
  const progress = Math.round((current / queue.length) * 100);

  const handleFlip = () => setFlipped(prev => !prev);

  const handleRate = useCallback((rating: Rating) => {
    if (!currentCard || !flipped) return;

    const isCorrect = rating >= 2;
    const newStudied = studied + 1;
    const newCorrect = correct + (isCorrect ? 1 : 0);
    setStudied(newStudied);
    setCorrect(newCorrect);

    // Background: sync card review
    fetch("/api/study/review", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ card_id: currentCard.id, deck_id: deckId, rating }),
    }).catch(() => {});

    if (current + 1 >= queue.length) {
      // Save study session in background
      const duration = Math.floor((Date.now() - startTime.current) / 1000);
      fetch("/api/study/review", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          session: true,
          deck_id: deckId,
          cards_studied: newStudied,
          cards_correct: newCorrect,
          duration,
        }),
      }).catch(() => {});
      onComplete({ studied: newStudied, correct: newCorrect });
    } else {
      setCurrent(p => p + 1);
      setFlipped(false);
    }
  }, [currentCard, flipped, studied, correct, current, queue.length, deckId, onComplete]);

  useEffect(() => {
    const handler = (e: KeyboardEvent) => {
      if (e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement) return;
      if (e.key === " " || e.code === "Space") {
        e.preventDefault();
        setFlipped(prev => !prev);
        return;
      }
      if (flipped) {
        if (e.key === "1") handleRate(0);
        if (e.key === "2") handleRate(1);
        if (e.key === "3") handleRate(2);
        if (e.key === "4") handleRate(3);
      }
    };
    window.addEventListener("keydown", handler);
    return () => window.removeEventListener("keydown", handler);
  }, [flipped, handleRate]);

  if (!currentCard) return null;

  return (
    <div className="animate-fade-in">
      <div className="mb-4">
        <div className="flex justify-between text-xs text-gray-500 dark:text-slate-400 mb-1.5">
          <span>{current + 1} / {queue.length}</span>
          <span>{progress}%</span>
        </div>
        <div className="h-1.5 bg-gray-200 dark:bg-slate-700 rounded-full overflow-hidden">
          <div className="h-full bg-indigo-600 transition-all duration-300 rounded-full" style={{ width: `${progress}%` }} />
        </div>
      </div>

      <SwipeCard
        onSwipeRight={flipped ? () => handleRate(2) : undefined}
        onSwipeLeft={flipped ? () => handleRate(0) : undefined}
        onSwipeUp={!flipped ? () => setFlipped(true) : undefined}
      >
        <FlashCard card={currentCard} flipped={flipped} onFlip={handleFlip} />
      </SwipeCard>

      {!flipped && (
        <p className="text-center text-xs text-gray-400 mt-2 md:hidden">Tap card or swipe up to flip</p>
      )}
      {flipped && (
        <p className="text-center text-xs text-gray-400 mt-1 md:hidden">Swipe right = Good · Swipe left = Again</p>
      )}

      {flipped && (
        <div className="mt-4 animate-slide-up">
          <p className="text-center text-xs text-gray-500 dark:text-slate-400 mb-3 hidden md:block">
            How well did you know this?
          </p>
          <div className="grid grid-cols-2 gap-3">
            {([0, 1, 2, 3] as Rating[]).map(r => (
              <button
                key={r}
                onClick={() => handleRate(r)}
                style={{ backgroundColor: RatingBg[r] }}
                className="text-white font-bold py-4 rounded-2xl transition-all active:scale-95 shadow-sm"
              >
                <span className="block text-xl">{r + 1}</span>
                <span className="block text-sm mt-0.5">{RatingLabel[r]}</span>
              </button>
            ))}
          </div>
          <p className="text-center text-xs text-gray-400 mt-3 hidden md:block">
            Keyboard: 1 Again · 2 Hard · 3 Good · 4 Easy
          </p>
        </div>
      )}
    </div>
  );
}
'@

# ── Fix deck [id] page to show next review date per card ─────────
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
            <div className="w-12 h-12 rounded-xl flex-shrink-0" style={{ backgroundColor: deck?.color }}/>
            <div>
              <h1 className="text-xl font-bold text-gray-900 dark:text-white">{deck?.name}</h1>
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
                      {/* Next review date */}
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
Write-Host "✅ Stats fixed + next review dates added!" -ForegroundColor Green
Write-Host ""
Write-Host "What was fixed:" -ForegroundColor Yellow
Write-Host "  - Study sessions now save properly to database" -ForegroundColor White
Write-Host "  - Stats chart will show data after next study session" -ForegroundColor White
Write-Host "  - Each card now shows next review date (Due today / Due in 3 days / etc)" -ForegroundColor White
Write-Host "  - Cards sorted by due date (most urgent first)" -ForegroundColor White
Write-Host ""
Write-Host "Run: git add . && git commit -m 'fix: stats tracking and next review dates' && git push" -ForegroundColor Cyan