"use client";
import { useEffect, useState, useCallback } from "react";
import { useParams, useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase-browser";
import StudySession from "@/components/StudySession";
import type { Card, Deck } from "@/types";
import { BookOpen } from "lucide-react";
import Link from "next/link";

export default function StudyPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [deck, setDeck] = useState<Deck | null>(null);
  const [dueCards, setDueCards] = useState<Card[]>([]);
  const [loading, setLoading] = useState(true);
  const [sessionDone, setSessionDone] = useState(false);
  const [sessionStats, setSessionStats] = useState({ studied: 0, correct: 0 });

  const loadDueCards = useCallback(async () => {
    const supabase = createClient();
    const today = new Date().toISOString();
    const [deckRes, cardsRes] = await Promise.all([
      supabase.from("decks").select("*").eq("id", id).single(),
      supabase.from("cards").select("*").eq("deck_id", id).lte("due_date", today).order("due_date").limit(50),
    ]);
    if (deckRes.error) { router.push("/decks"); return; }
    setDeck(deckRes.data); setDueCards(cardsRes.data ?? []); setLoading(false);
  }, [id, router]);

  useEffect(() => { loadDueCards(); }, [loadDueCards]);

  if (loading) return <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900"><div className="animate-spin w-10 h-10 border-4 border-indigo-600 border-t-transparent rounded-full"/></div>;

  if (sessionDone) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="text-center max-w-sm">
        <div className="text-6xl mb-4">🎉</div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white mb-2">Session Complete!</h2>
        <p className="text-gray-500 dark:text-slate-400 mb-6">You reviewed <strong>{sessionStats.studied}</strong> cards with a <strong>{sessionStats.studied > 0 ? Math.round((sessionStats.correct/sessionStats.studied)*100) : 0}%</strong> correct rate.</p>
        <div className="flex gap-3 justify-center">
          <button onClick={() => { setSessionDone(false); loadDueCards(); }} className="px-5 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition">Study Again</button>
          <Link href={`/decks/${id}`} className="px-5 py-2.5 border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 font-medium rounded-lg hover:bg-gray-50 dark:hover:bg-slate-700 transition">Back to Deck</Link>
        </div>
      </div>
    </div>
  );

  if (dueCards.length === 0) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="text-center max-w-sm">
        <div className="text-6xl mb-4">✅</div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white mb-2">All caught up!</h2>
        <p className="text-gray-500 dark:text-slate-400 mb-6">No cards due for <strong>{deck?.name}</strong> right now.</p>
        <Link href={`/decks/${id}`} className="px-5 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition">Back to Deck</Link>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <div className="max-w-2xl mx-auto px-4 py-6">
        <div className="flex items-center justify-between mb-8">
          <div className="flex items-center gap-2"><BookOpen className="text-indigo-600" size={20}/><span className="font-semibold text-gray-900 dark:text-white">{deck?.name}</span></div>
          <Link href={`/decks/${id}`} className="text-sm text-gray-500 hover:text-gray-700 dark:text-slate-400 transition">Exit</Link>
        </div>
        <StudySession cards={dueCards} deckId={id} onComplete={(stats) => { setSessionStats(stats); setSessionDone(true); }}/>
      </div>
    </div>
  );
}
