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
  const [startTime] = useState(Date.now());
  const currentCard = queue[current];
  const progress = Math.round((current / queue.length) * 100);

  const handleRate = useCallback(async (rating: Rating) => {
    if (!currentCard || loading || !flipped) return;
    setLoading(true);
    await fetch("/api/study/review", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ card_id: currentCard.id, deck_id: deckId, rating }),
    });
    const isCorrect = rating >= 2;
    const newStudied = studied + 1, newCorrect = correct + (isCorrect ? 1 : 0);
    setStudied(newStudied); setCorrect(newCorrect);
    if (current + 1 >= queue.length) {
      onComplete({ studied: newStudied, correct: newCorrect });
    } else {
      setCurrent(p => p + 1); setFlipped(false); setLoading(false);
    }
  }, [currentCard, loading, flipped, studied, correct, current, queue.length, deckId, onComplete]);

  // Keyboard shortcuts
  useEffect(() => {
    const handler = (e: KeyboardEvent) => {
      if (e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement) return;
      if (e.key === " " || e.code === "Space") { e.preventDefault(); if (!flipped) setFlipped(true); }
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
    <div className="animate-fade-in pb-24 md:pb-0">
      {/* Progress */}
      <div className="mb-6">
        <div className="flex justify-between text-sm text-gray-500 dark:text-slate-400 mb-2">
          <span>{current + 1} / {queue.length}</span><span>{progress}%</span>
        </div>
        <div className="h-2 bg-gray-200 dark:bg-slate-700 rounded-full overflow-hidden">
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
          <FlashCard card={currentCard} onFlip={setFlipped} />
        </SwipeCard>
      </div>

      {/* Mobile swipe hints */}
      {!flipped && (
        <p className="text-center text-xs text-gray-400 mt-3 md:hidden">
          Swipe up to flip
        </p>
      )}
      {flipped && (
        <p className="text-center text-xs text-gray-400 mt-1 md:hidden">
          Swipe right = Good · Swipe left = Again
        </p>
      )}

      {/* Rating buttons */}
      {flipped && (
        <div className="mt-6 animate-slide-up">
          <p className="text-center text-sm text-gray-500 dark:text-slate-400 mb-3 hidden md:block">How well did you know this?</p>
          <div className="grid grid-cols-4 gap-2 md:gap-3">
            {([0, 1, 2, 3] as Rating[]).map(r => (
              <button key={r} onClick={() => handleRate(r)} disabled={loading}
                className={`${RatingColor[r]} text-white font-semibold py-3 md:py-3 rounded-xl transition disabled:opacity-50 active:scale-95`}>
                <span className="block text-base md:text-lg">{r + 1}</span>
                <span className="block text-xs mt-0.5">{RatingLabel[r]}</span>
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
