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
