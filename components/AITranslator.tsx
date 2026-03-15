"use client";
import { useState } from "react";
import { X, Sparkles, Plus, Loader2 } from "lucide-react";

interface TranslateResult {
  word: string;
  translation: string;
  pronunciation: string;
  example: string;
  example_translation: string;
  part_of_speech: string;
}

interface Props {
  deckId: string;
  onClose: () => void;
  onAdded: () => void;
}

const LANGUAGES = [
  "English",
  "French",
  "Spanish",
  "Japanese",
  "Chinese",
  "Korean",
  "German",
  "Khmer",
];

export default function AITranslator({ deckId, onClose, onAdded }: Props) {
  const [word, setWord] = useState("");
  const [targetLang, setTargetLang] = useState("English");
  const [result, setResult] = useState<TranslateResult | null>(null);
  const [loading, setLoading] = useState(false);
  const [adding, setAdding] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState(false);

  const translate = async () => {
    if (!word.trim()) return;
    setLoading(true);
    setError("");
    setResult(null);
    setSuccess(false);
    const res = await fetch("/api/ai/translate", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ word: word.trim(), targetLanguage: targetLang }),
    });
    const data = await res.json();
    if (!res.ok) {
      setError(data.error ?? "Failed.");
      setLoading(false);
      return;
    }
    setResult(data);
    setLoading(false);
  };

  const addToFlashcard = async () => {
    if (!result) return;
    setAdding(true);
    const res = await fetch("/api/cards", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        deck_id: deckId,
        front: `${result.word} (${result.part_of_speech})`,
        back: `${result.translation}\n\n📝 ${result.example}\n💬 ${result.example_translation}`,
        hint: result.pronunciation
          ? `Pronunciation: ${result.pronunciation}`
          : "",
      }),
    });
    if (res.ok) {
      setSuccess(true);
      onAdded();
      setTimeout(() => {
        setSuccess(false);
        setResult(null);
        setWord("");
      }, 2000);
    }
    setAdding(false);
  };

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 w-full max-w-lg shadow-xl">
        {/* Header */}
        <div className="flex items-center justify-between p-5 border-b border-gray-200 dark:border-slate-700">
          <div className="flex items-center gap-2">
            <div className="w-8 h-8 bg-purple-100 dark:bg-purple-900/30 rounded-lg flex items-center justify-center">
              <Sparkles
                size={16}
                className="text-purple-600 dark:text-purple-400"
              />
            </div>
            <h3 className="font-semibold text-gray-900 dark:text-white">
              AI Translator
            </h3>
          </div>
          <button onClick={onClose}>
            <X
              size={20}
              className="text-gray-400 hover:text-gray-600 dark:hover:text-slate-200"
            />
          </button>
        </div>

        <div className="p-5 space-y-4">
          {/* Input */}
          <div className="flex gap-2">
            <input
              value={word}
              onChange={(e) => setWord(e.target.value.slice(0, 200))}
              onKeyDown={(e) => e.key === "Enter" && translate()}
              placeholder="Type a word or phrase..."
              className="flex-1 px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-purple-500 outline-none text-sm"
            />
            <select
              value={targetLang}
              onChange={(e) => setTargetLang(e.target.value)}
              className="px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-purple-500 outline-none text-sm"
            >
              {LANGUAGES.map((l) => (
                <option key={l}>{l}</option>
              ))}
            </select>
          </div>

          <button
            onClick={translate}
            disabled={loading || !word.trim()}
            className="w-full bg-purple-600 hover:bg-purple-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
          >
            {loading ? (
              <>
                <Loader2 size={16} className="animate-spin" /> Translating...
              </>
            ) : (
              <>
                <Sparkles size={16} /> Translate
              </>
            )}
          </button>

          {error && (
            <div className="text-red-600 text-sm bg-red-50 dark:bg-red-900/20 px-4 py-3 rounded-xl">
              {error}
            </div>
          )}

          {/* Result */}
          {result && (
            <div className="bg-gray-50 dark:bg-slate-700/50 rounded-xl p-4 space-y-3">
              <div className="flex items-start justify-between">
                <div>
                  <p className="text-lg font-bold text-gray-900 dark:text-white">
                    {result.word}
                  </p>
                  <p className="text-xs text-gray-400">
                    {result.part_of_speech} · {result.pronunciation}
                  </p>
                </div>
                <p className="text-lg font-semibold text-purple-600 dark:text-purple-400">
                  {result.translation}
                </p>
              </div>
              <div className="border-t border-gray-200 dark:border-slate-600 pt-3">
                <p className="text-sm text-gray-600 dark:text-slate-300 italic">
                  &quot;{result.example}&quot;
                </p>
                <p className="text-xs text-gray-400 mt-1">
                  {result.example_translation}
                </p>
              </div>

              {success ? (
                <div className="text-center py-2 text-green-600 font-medium">
                  ✅ Added to flashcards!
                </div>
              ) : (
                <button
                  onClick={addToFlashcard}
                  disabled={adding}
                  className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
                >
                  {adding ? (
                    <Loader2 size={16} className="animate-spin" />
                  ) : (
                    <Plus size={16} />
                  )}
                  Add to Flashcards
                </button>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
