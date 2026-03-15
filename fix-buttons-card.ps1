# Fix rating buttons colors and card text cutoff
Write-Host "Fixing buttons and card..." -ForegroundColor Cyan

# Fix types/index.ts - ensure all rating colors are correct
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
  0: "Again",
  1: "Hard",
  2: "Good",
  3: "Easy",
};

// Use inline styles instead of Tailwind for guaranteed color rendering
export const RatingBg: Record<Rating, string> = {
  0: "#ef4444",
  1: "#f97316",
  2: "#22c55e",
  3: "#3b82f6",
};

export const RatingColor: Record<Rating, string> = {
  0: "bg-red-500 hover:bg-red-600",
  1: "bg-orange-500 hover:bg-orange-600",
  2: "bg-green-500 hover:bg-green-600",
  3: "bg-blue-500 hover:bg-blue-600",
};
'@

# Fix StudySession to use inline styles for button colors (guaranteed on all devices)
Set-Content "components\StudySession.tsx" @'
"use client";
import { useState, useEffect, useCallback } from "react";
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
  const [loading, setLoading] = useState(false);
  const currentCard = queue[current];
  const progress = Math.round((current / queue.length) * 100);

  const handleFlip = () => setFlipped(prev => !prev);

  const handleRate = useCallback(async (rating: Rating) => {
    if (!currentCard || loading || !flipped) return;
    setLoading(true);
    await fetch("/api/study/review", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ card_id: currentCard.id, deck_id: deckId, rating }),
    });
    const isCorrect = rating >= 2;
    const newStudied = studied + 1;
    const newCorrect = correct + (isCorrect ? 1 : 0);
    setStudied(newStudied);
    setCorrect(newCorrect);
    if (current + 1 >= queue.length) {
      onComplete({ studied: newStudied, correct: newCorrect });
    } else {
      setCurrent(p => p + 1);
      setFlipped(false);
      setLoading(false);
    }
  }, [currentCard, loading, flipped, studied, correct, current, queue.length, deckId, onComplete]);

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
      {/* Progress */}
      <div className="mb-4">
        <div className="flex justify-between text-xs text-gray-500 dark:text-slate-400 mb-1.5">
          <span>{current + 1} / {queue.length}</span>
          <span>{progress}%</span>
        </div>
        <div className="h-1.5 bg-gray-200 dark:bg-slate-700 rounded-full overflow-hidden">
          <div className="h-full bg-indigo-600 transition-all duration-300 rounded-full" style={{ width: `${progress}%` }} />
        </div>
      </div>

      {/* Card */}
      <SwipeCard
        onSwipeRight={flipped ? () => handleRate(2) : undefined}
        onSwipeLeft={flipped ? () => handleRate(0) : undefined}
        onSwipeUp={!flipped ? () => setFlipped(true) : undefined}
      >
        <FlashCard card={currentCard} flipped={flipped} onFlip={handleFlip} />
      </SwipeCard>

      {/* Swipe hints */}
      {!flipped && (
        <p className="text-center text-xs text-gray-400 mt-2 md:hidden">Tap card or swipe up to flip</p>
      )}
      {flipped && (
        <p className="text-center text-xs text-gray-400 mt-1 md:hidden">Swipe right = Good · Swipe left = Again</p>
      )}

      {/* Rating buttons — using inline styles for guaranteed colors on all devices */}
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
                disabled={loading}
                style={{ backgroundColor: RatingBg[r] }}
                className="text-white font-bold py-4 rounded-2xl transition-all disabled:opacity-50 active:scale-95 shadow-sm"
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

# Fix FlashCard — ensure back text is always fully visible
Set-Content "components\FlashCard.tsx" @'
"use client";
import { useState, useEffect } from "react";
import type { Card } from "@/types";
import { Lightbulb } from "lucide-react";

interface Props {
  card: Card;
  flipped?: boolean;
  onFlip?: (flipped: boolean) => void;
}

export default function FlashCard({ card, flipped = false, onFlip }: Props) {
  const [showHint, setShowHint] = useState(false);

  useEffect(() => { setShowHint(false); }, [card.id]);

  const handleFlip = () => onFlip?.(!flipped);

  return (
    <div className="w-full">
      {/* Front */}
      {!flipped && (
        <div
          onClick={handleFlip}
          className="w-full bg-white dark:bg-slate-800 border-2 border-gray-200 dark:border-slate-700 shadow-sm rounded-2xl cursor-pointer animate-fade-in"
          style={{ minHeight: "200px" }}
        >
          <div className="flex flex-col items-center justify-center p-5 pb-8 text-center relative" style={{ minHeight: "200px" }}>
            <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-3">Question</p>
            <p className="text-base sm:text-lg font-semibold text-gray-900 dark:text-white leading-relaxed break-words w-full">
              {card.front}
            </p>
            {card.hint && !showHint && (
              <button
                onClick={e => { e.stopPropagation(); setShowHint(true); }}
                className="mt-3 flex items-center gap-1.5 text-sm text-amber-600"
              >
                <Lightbulb size={14} /> Show hint
              </button>
            )}
            {showHint && card.hint && (
              <p className="mt-2 text-sm text-amber-600 italic break-words w-full">💡 {card.hint}</p>
            )}
            <p className="absolute bottom-2 text-xs text-gray-400 left-0 right-0 text-center">Tap to reveal</p>
          </div>
        </div>
      )}

      {/* Back */}
      {flipped && (
        <div
          onClick={handleFlip}
          className="w-full bg-indigo-50 dark:bg-indigo-900/20 border-2 border-indigo-300 dark:border-indigo-700 shadow-sm rounded-2xl cursor-pointer animate-fade-in"
          style={{ minHeight: "200px" }}
        >
          <div className="flex flex-col items-center justify-center p-5 text-center" style={{ minHeight: "200px" }}>
            <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-3">Answer</p>
            <p className="text-base sm:text-lg text-gray-900 dark:text-white leading-relaxed break-words w-full">
              {card.back}
            </p>
          </div>
        </div>
      )}

      <p className="text-center text-xs text-gray-400 mt-2 hidden md:block">Press Space to flip</p>
    </div>
  );
}
'@

Write-Host ""
Write-Host "✅ Fixed!" -ForegroundColor Green
Write-Host ""
Write-Host "What was fixed:" -ForegroundColor Yellow
Write-Host "  - All 4 rating buttons now have guaranteed colors on all devices" -ForegroundColor White
Write-Host "  - Card text never gets cut off (no more 3D flip overflow issues)" -ForegroundColor White
Write-Host "  - Simpler flip animation (fade instead of 3D) = works on Oppo A31" -ForegroundColor White
Write-Host ""
Write-Host "Run: git add . && git commit -m 'fix: rating button colors and card layout' && git push" -ForegroundColor Cyan