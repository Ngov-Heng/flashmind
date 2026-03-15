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
