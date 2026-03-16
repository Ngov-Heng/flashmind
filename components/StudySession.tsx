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
