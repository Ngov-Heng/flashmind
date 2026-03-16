"use client";
import { useState } from "react";
import {
  X,
  Sparkles,
  Loader2,
  Plus,
  Check,
  ChevronDown,
  ChevronUp,
} from "lucide-react";

interface GeneratedCard {
  front: string;
  back: string;
  hint: string;
}
interface Props {
  deckId: string;
  onClose: () => void;
  onAdded: () => void;
}

export default function AIDeckGenerator({ deckId, onClose, onAdded }: Props) {
  const [topic, setTopic] = useState("");
  const [count, setCount] = useState(10);
  const [language, setLanguage] = useState("");
  const [cards, setCards] = useState<GeneratedCard[]>([]);
  const [selected, setSelected] = useState<Set<number>>(new Set());
  const [expanded, setExpanded] = useState<Set<number>>(new Set());
  const [loading, setLoading] = useState(false);
  const [adding, setAdding] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState(false);

  const generate = async () => {
    if (!topic.trim()) return;
    setLoading(true);
    setError("");
    setCards([]);
    setSelected(new Set());
    setExpanded(new Set());
    setSuccess(false);
    const res = await fetch("/api/ai/generate-deck", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ topic: topic.trim(), count, language }),
    });
    const data = await res.json();
    if (!res.ok) {
      setError(data.error ?? "Failed.");
      setLoading(false);
      return;
    }
    setCards(data.cards);
    setSelected(new Set(data.cards.map((_: any, i: number) => i)));
    setLoading(false);
  };

  const toggleCard = (i: number) => {
    setSelected((prev) => {
      const next = new Set(prev);
      next.has(i) ? next.delete(i) : next.add(i);
      return next;
    });
  };

  const toggleExpand = (i: number, e: React.MouseEvent) => {
    e.stopPropagation();
    setExpanded((prev) => {
      const next = new Set(prev);
      next.has(i) ? next.delete(i) : next.add(i);
      return next;
    });
  };

  const addSelected = async () => {
    if (selected.size === 0) return;
    setAdding(true);
    const toAdd = cards
      .filter((_, i) => selected.has(i))
      .map((c) => ({
        deck_id: deckId,
        front: c.front.slice(0, 500),
        back: c.back.slice(0, 1000),
        hint: c.hint?.slice(0, 200) || null,
      }));
    for (const card of toAdd) {
      await fetch("/api/cards", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(card),
      });
    }
    setSuccess(true);
    onAdded();
    setTimeout(() => {
      onClose();
    }, 2000);
    setAdding(false);
  };

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 w-full max-w-lg shadow-xl max-h-[90vh] flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between p-5 border-b border-gray-200 dark:border-slate-700 flex-shrink-0">
          <div className="flex items-center gap-2">
            <div className="w-8 h-8 bg-indigo-100 dark:bg-indigo-900/30 rounded-lg flex items-center justify-center">
              <Sparkles
                size={16}
                className="text-indigo-600 dark:text-indigo-400"
              />
            </div>
            <h3 className="font-semibold text-gray-900 dark:text-white">
              AI Deck Generator
            </h3>
          </div>
          <button onClick={onClose}>
            <X
              size={20}
              className="text-gray-400 hover:text-gray-600 dark:hover:text-slate-200"
            />
          </button>
        </div>

        <div className="p-5 space-y-4 overflow-y-auto flex-1">
          {/* Topic input */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">
              Topic
            </label>
            <input
              value={topic}
              onChange={(e) => setTopic(e.target.value.slice(0, 200))}
              onKeyDown={(e) => e.key === "Enter" && generate()}
              placeholder=""
              className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">
                Number of cards
              </label>
              <select
                value={count}
                onChange={(e) => setCount(Number(e.target.value))}
                className="w-full px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
              >
                {[5, 10, 15, 20].map((n) => (
                  <option key={n} value={n}>
                    {n} cards
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">
                Language (optional)
              </label>
              <input
                value={language}
                onChange={(e) => setLanguage(e.target.value.slice(0, 50))}
                placeholder=""
                className="w-full px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
              />
            </div>
          </div>

          <button
            onClick={generate}
            disabled={loading || !topic.trim()}
            className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
          >
            {loading ? (
              <>
                <Loader2 size={16} className="animate-spin" /> Generating...
              </>
            ) : (
              <>
                <Sparkles size={16} /> Generate Cards
              </>
            )}
          </button>

          {error && (
            <div className="text-red-600 text-sm bg-red-50 dark:bg-red-900/20 px-4 py-3 rounded-xl">
              {error}
            </div>
          )}

          {/* Generated cards */}
          {cards.length > 0 && (
            <div>
              <div className="flex items-center justify-between mb-3">
                <p className="text-sm font-medium text-gray-700 dark:text-slate-300">
                  {selected.size} of {cards.length} selected
                </p>
                <div className="flex gap-3">
                  <button
                    onClick={() => setSelected(new Set(cards.map((_, i) => i)))}
                    className="text-xs text-indigo-600 hover:underline"
                  >
                    All
                  </button>
                  <button
                    onClick={() => setSelected(new Set())}
                    className="text-xs text-gray-500 hover:underline"
                  >
                    None
                  </button>
                  <button
                    onClick={() => setExpanded(new Set(cards.map((_, i) => i)))}
                    className="text-xs text-indigo-600 hover:underline"
                  >
                    Expand all
                  </button>
                  <button
                    onClick={() => setExpanded(new Set())}
                    className="text-xs text-gray-500 hover:underline"
                  >
                    Collapse
                  </button>
                </div>
              </div>

              <div className="space-y-2 max-h-80 overflow-y-auto pr-1">
                {cards.map((card, i) => (
                  <div
                    key={i}
                    onClick={() => toggleCard(i)}
                    className={`rounded-xl border cursor-pointer transition ${selected.has(i) ? "border-indigo-400 bg-indigo-50 dark:bg-indigo-900/20" : "border-gray-200 dark:border-slate-600 bg-gray-50 dark:bg-slate-700/50 opacity-60"}`}
                  >
                    {/* Card header row */}
                    <div className="flex items-center gap-2 p-3">
                      <div
                        className={`w-5 h-5 rounded-full border-2 flex-shrink-0 flex items-center justify-center ${selected.has(i) ? "bg-indigo-600 border-indigo-600" : "border-gray-300 dark:border-slate-500"}`}
                      >
                        {selected.has(i) && (
                          <Check size={12} className="text-white" />
                        )}
                      </div>
                      <div className="flex-1 min-w-0">
                        <p className="text-sm font-medium text-gray-900 dark:text-white truncate">
                          {card.front}
                        </p>
                        {!expanded.has(i) && (
                          <p className="text-xs text-gray-500 dark:text-slate-400 truncate">
                            {card.back}
                          </p>
                        )}
                      </div>
                      {/* Expand toggle */}
                      <button
                        onClick={(e) => toggleExpand(i, e)}
                        className="flex-shrink-0 p-1 rounded-lg hover:bg-indigo-100 dark:hover:bg-indigo-800 text-gray-400 hover:text-indigo-600 transition"
                      >
                        {expanded.has(i) ? (
                          <ChevronUp size={15} />
                        ) : (
                          <ChevronDown size={15} />
                        )}
                      </button>
                    </div>

                    {/* Expanded view */}
                    {expanded.has(i) && (
                      <div
                        className="px-4 pb-3 border-t border-indigo-200 dark:border-indigo-700/50 pt-3 space-y-2"
                        onClick={(e) => e.stopPropagation()}
                      >
                        <div>
                          <p className="text-xs font-semibold text-indigo-500 uppercase tracking-wide mb-0.5">
                            Front
                          </p>
                          <p className="text-sm text-gray-900 dark:text-white">
                            {card.front}
                          </p>
                        </div>
                        <div>
                          <p className="text-xs font-semibold text-indigo-500 uppercase tracking-wide mb-0.5">
                            Back
                          </p>
                          <p className="text-sm text-gray-700 dark:text-slate-300">
                            {card.back}
                          </p>
                        </div>
                        {card.hint && (
                          <div>
                            <p className="text-xs font-semibold text-amber-500 uppercase tracking-wide mb-0.5">
                              Hint
                            </p>
                            <p className="text-sm text-amber-600 dark:text-amber-400">
                              💡 {card.hint}
                            </p>
                          </div>
                        )}
                      </div>
                    )}
                  </div>
                ))}
              </div>
            </div>
          )}

          {success && (
            <div className="text-center py-3 text-green-600 font-medium">
              ✅ Cards added to your deck!
            </div>
          )}
        </div>

        {cards.length > 0 && !success && (
          <div className="p-5 border-t border-gray-200 dark:border-slate-700 flex-shrink-0">
            <button
              onClick={addSelected}
              disabled={adding || selected.size === 0}
              className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
            >
              {adding ? (
                <Loader2 size={16} className="animate-spin" />
              ) : (
                <Plus size={16} />
              )}
              Add {selected.size} Cards to Deck
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
