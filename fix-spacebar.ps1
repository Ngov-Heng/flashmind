# Fix spacebar card flip
Write-Host "Fixing spacebar flip..." -ForegroundColor Cyan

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

export default function FlashCard({ card, flipped: controlledFlip, onFlip }: Props) {
  const [internalFlipped, setInternalFlipped] = useState(false);
  const [showHint, setShowHint] = useState(false);

  // Use controlled flip if provided, otherwise use internal state
  const flipped = controlledFlip !== undefined ? controlledFlip : internalFlipped;

  useEffect(() => {
    setInternalFlipped(false);
    setShowHint(false);
  }, [card.id]);

  // Sync internal state when controlled flip resets
  useEffect(() => {
    if (controlledFlip === false) setInternalFlipped(false);
  }, [controlledFlip]);

  const handleFlip = () => {
    const next = !flipped;
    setInternalFlipped(next);
    onFlip?.(next);
  };

  return (
    <div className="w-full">
      <div
        className="perspective w-full cursor-pointer"
        onClick={handleFlip}
        style={{ minHeight: "220px" }}
      >
        <div
          className={`card-inner w-full ${flipped ? "flipped" : ""}`}
          style={{ minHeight: "220px" }}
        >
          {/* Front */}
          <div
            className="card-face bg-white dark:bg-slate-800 border-2 border-gray-200 dark:border-slate-700 shadow-sm"
            style={{ position: "relative", minHeight: "220px", backfaceVisibility: "hidden", WebkitBackfaceVisibility: "hidden" }}
          >
            <div className="w-full flex flex-col items-center justify-center p-5 pb-8 text-center">
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-3">Question</p>
              <p className="text-base sm:text-lg font-semibold text-gray-900 dark:text-white leading-relaxed break-words w-full">
                {card.front}
              </p>
              {card.hint && !showHint && (
                <button
                  onClick={e => { e.stopPropagation(); setShowHint(true); }}
                  className="mt-3 flex items-center gap-1.5 text-sm text-amber-600 hover:text-amber-700"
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

          {/* Back */}
          <div
            className="card-face card-back bg-indigo-50 dark:bg-indigo-900/20 border-2 border-indigo-200 dark:border-indigo-800 shadow-sm"
            style={{ position: "absolute", top: 0, left: 0, right: 0, minHeight: "220px", backfaceVisibility: "hidden", WebkitBackfaceVisibility: "hidden", transform: "rotateY(180deg)" }}
          >
            <div className="w-full flex flex-col items-center justify-center p-5 text-center" style={{ maxHeight: "60vh", overflowY: "auto" }}>
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-3">Answer</p>
              <p className="text-base sm:text-lg text-gray-900 dark:text-white leading-relaxed break-words w-full">
                {card.back}
              </p>
            </div>
          </div>
        </div>
      </div>
      <p className="text-center text-xs text-gray-400 mt-2 hidden md:block">Press Space to flip</p>
    </div>
  );
}
'@

Set-Content "components\StudySession.tsx" @'
"use client";
import { useState, useEffect, useCallback } from "react";
import type { Card, Rating } from "@/types";
import { RatingLabel, RatingColor } from "@/types";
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

  const handleFlip = () => {
    setFlipped(prev => !prev);
  };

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

  // Keyboard shortcuts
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
      {/* Progress bar */}
      <div className="mb-4">
        <div className="flex justify-between text-xs text-gray-500 dark:text-slate-400 mb-1.5">
          <span>{current + 1} / {queue.length}</span>
          <span>{progress}%</span>
        </div>
        <div className="h-1.5 bg-gray-200 dark:bg-slate-700 rounded-full overflow-hidden">
          <div className="h-full bg-indigo-600 transition-all duration-300 rounded-full" style={{ width: `${progress}%` }} />
        </div>
      </div>

      {/* Swipeable card */}
      <div className="relative">
        <SwipeCard
          onSwipeRight={flipped ? () => handleRate(2) : undefined}
          onSwipeLeft={flipped ? () => handleRate(0) : undefined}
          onSwipeUp={!flipped ? () => setFlipped(true) : undefined}
        >
          <FlashCard card={currentCard} flipped={flipped} onFlip={handleFlip} />
        </SwipeCard>
      </div>

      {/* Swipe hints */}
      {!flipped && (
        <p className="text-center text-xs text-gray-400 mt-2 md:hidden">Tap card or swipe up to flip</p>
      )}
      {flipped && (
        <p className="text-center text-xs text-gray-400 mt-1 md:hidden">Swipe right = Good · Swipe left = Again</p>
      )}

      {/* Rating buttons */}
      {flipped && (
        <div className="mt-4 animate-slide-up">
          <p className="text-center text-xs text-gray-500 dark:text-slate-400 mb-2 hidden md:block">
            How well did you know this?
          </p>
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
            {([0, 1, 2, 3] as Rating[]).map(r => (
              <button
                key={r}
                onClick={() => handleRate(r)}
                disabled={loading}
                className={`${RatingColor[r]} text-white font-semibold py-3 rounded-xl transition disabled:opacity-50 active:scale-95`}
              >
                <span className="block text-base">{r + 1}</span>
                <span className="block text-xs mt-0.5">{RatingLabel[r]}</span>
              </button>
            ))}
          </div>
          <p className="text-center text-xs text-gray-400 mt-2 hidden md:block">
            Keyboard: 1 Again · 2 Hard · 3 Good · 4 Easy
          </p>
        </div>
      )}
    </div>
  );
}
'@

Write-Host ""
Write-Host "✅ Spacebar flip fixed!" -ForegroundColor Green
Write-Host "Run: git add . && git commit -m 'fix: spacebar card flip' && git push" -ForegroundColor Cyan