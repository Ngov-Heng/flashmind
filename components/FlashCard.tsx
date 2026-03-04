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
      <div className="perspective w-full" style={{ height: "320px" }} onClick={handleFlip}>
        <div className={`card-inner w-full h-full cursor-pointer ${flipped ? "flipped" : ""}`}>
          <div className="card-face bg-white dark:bg-slate-800 border-2 border-gray-200 dark:border-slate-700 shadow-sm">
            <div className="text-center p-8 w-full relative">
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-4">Question</p>
              <p className="text-xl font-semibold text-gray-900 dark:text-white leading-relaxed">{card.front}</p>
              {card.hint && !showHint && !flipped && (
                <button onClick={e => { e.stopPropagation(); setShowHint(true); }} className="mt-6 flex items-center gap-1.5 text-sm text-amber-600 hover:text-amber-700 mx-auto">
                  <Lightbulb size={15} /> Show hint
                </button>
              )}
              {showHint && card.hint && <p className="mt-4 text-sm text-amber-600 italic">💡 {card.hint}</p>}
              <p className="absolute bottom-4 text-xs text-gray-400 left-0 right-0 text-center">Click to reveal</p>
            </div>
          </div>
          <div className="card-face card-back bg-indigo-50 dark:bg-indigo-900/20 border-2 border-indigo-200 dark:border-indigo-800 shadow-sm">
            <div className="text-center p-8 w-full">
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-4">Answer</p>
              <p className="text-xl text-gray-900 dark:text-white leading-relaxed">{card.back}</p>
            </div>
          </div>
        </div>
      </div>
      <p className="text-center text-xs text-gray-400 mt-2">Press Space to flip</p>
    </div>
  );
}
