# Fix: Add Study All option when no cards are due
Write-Host "Adding Study All feature..." -ForegroundColor Cyan

Set-Content -LiteralPath "app\decks\[id]\study\page.tsx" @'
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
  const [allCards, setAllCards] = useState<Card[]>([]);
  const [studyAll, setStudyAll] = useState(false);
  const [loading, setLoading] = useState(true);
  const [sessionDone, setSessionDone] = useState(false);
  const [sessionStats, setSessionStats] = useState({ studied: 0, correct: 0 });

  const loadCards = useCallback(async () => {
    const supabase = createClient();
    const today = new Date().toISOString();
    const [deckRes, dueRes, allRes] = await Promise.all([
      supabase.from("decks").select("*").eq("id", id).single(),
      supabase.from("cards").select("*").eq("deck_id", id).lte("due_date", today).order("due_date").limit(50),
      supabase.from("cards").select("*").eq("deck_id", id).order("created_at").limit(50),
    ]);
    if (deckRes.error) { router.push("/decks"); return; }
    setDeck(deckRes.data);
    setDueCards(dueRes.data ?? []);
    setAllCards(allRes.data ?? []);
    setLoading(false);
  }, [id, router]);

  useEffect(() => { loadCards(); }, [loadCards]);

  const activeCards = studyAll ? allCards : dueCards;

  if (loading) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900">
      <div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full" />
    </div>
  );

  if (sessionDone) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="text-center max-w-sm w-full">
        <div className="text-5xl mb-4">🎉</div>
        <h2 className="text-xl font-bold text-gray-900 dark:text-white mb-2">Session Complete!</h2>
        <p className="text-gray-500 dark:text-slate-400 mb-6 text-sm">
          You reviewed <strong>{sessionStats.studied}</strong> cards with a{" "}
          <strong>{sessionStats.studied > 0 ? Math.round((sessionStats.correct / sessionStats.studied) * 100) : 0}%</strong> correct rate.
        </p>
        <div className="flex gap-3 justify-center">
          <button onClick={() => { setSessionDone(false); setStudyAll(false); loadCards(); }}
            className="px-5 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition text-sm">
            Study Again
          </button>
          <Link href={`/decks/${id}`}
            className="px-5 py-2.5 border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 font-medium rounded-lg hover:bg-gray-50 dark:hover:bg-slate-700 transition text-sm">
            Back to Deck
          </Link>
        </div>
      </div>
    </div>
  );

  // No due cards — show options
  if (dueCards.length === 0 && !studyAll) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="text-center max-w-sm w-full">
        <div className="text-5xl mb-4">✅</div>
        <h2 className="text-xl font-bold text-gray-900 dark:text-white mb-2">All caught up!</h2>
        <p className="text-gray-500 dark:text-slate-400 mb-6 text-sm">
          No cards due for <strong>{deck?.name}</strong> right now.
          <br />Your next review is scheduled by the spaced repetition system.
        </p>
        <div className="flex flex-col gap-3">
          {allCards.length > 0 && (
            <button onClick={() => setStudyAll(true)}
              className="w-full px-5 py-3 bg-indigo-600 hover:bg-indigo-700 text-white font-semibold rounded-xl transition text-sm">
              📚 Study All {allCards.length} Cards Anyway
            </button>
          )}
          <Link href={`/decks/${id}`}
            className="w-full px-5 py-3 border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 font-medium rounded-xl hover:bg-gray-50 dark:hover:bg-slate-700 transition text-sm text-center">
            Back to Deck
          </Link>
        </div>
        <p className="text-xs text-gray-400 mt-4">
          💡 Tip: Studying ahead of schedule is less effective but still helpful for practice!
        </p>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <div className="max-w-xl mx-auto px-4 py-4">
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center gap-2">
            <BookOpen className="text-indigo-600 flex-shrink-0" size={18} />
            <div>
              <span className="font-semibold text-gray-900 dark:text-white text-sm truncate max-w-[180px] block">{deck?.name}</span>
              {studyAll && <span className="text-xs text-amber-500">Practice mode — all cards</span>}
            </div>
          </div>
          <Link href={`/decks/${id}`}
            className="text-sm text-gray-500 hover:text-gray-700 dark:text-slate-400 transition flex-shrink-0">
            ✕ Exit
          </Link>
        </div>

        <StudySession
          cards={activeCards}
          deckId={id}
          onComplete={(stats) => { setSessionStats(stats); setSessionDone(true); }}
        />
      </div>
    </div>
  );
}
'@

Write-Host ""
Write-Host "✅ Study All feature added!" -ForegroundColor Green
Write-Host ""
Write-Host "What was added:" -ForegroundColor Yellow
Write-Host "  - When no cards due: shows 'Study All X Cards Anyway' button" -ForegroundColor White
Write-Host "  - Practice mode label so user knows they are studying ahead" -ForegroundColor White
Write-Host "  - Tip explaining why scheduled review is better" -ForegroundColor White
Write-Host ""
Write-Host "Run: git add . && git commit -m 'feat: study all cards option' && git push" -ForegroundColor Cyan