# AI Features Setup Script
Write-Host "Adding Gemini AI features..." -ForegroundColor Cyan

# ── app/api/ai/translate/route.ts ────────────────────────────────
New-Item -ItemType Directory -Force -Path "app\api\ai\translate" | Out-Null
Set-Content "app\api\ai\translate\route.ts" @'
import { NextResponse } from "next/server";
import { requireAuth } from "@/lib/supabase-server";

export async function POST(req: Request) {
  try {
    await requireAuth();
    const { word, targetLanguage } = await req.json();

    if (!word || typeof word !== "string") {
      return NextResponse.json({ error: "Word is required." }, { status: 400 });
    }

    const prompt = `You are a language expert. Translate the word or phrase "${word.slice(0, 200)}" to ${targetLanguage || "English"}.

Respond ONLY with a valid JSON object in this exact format, no markdown, no extra text:
{
  "word": "${word}",
  "translation": "the translation here",
  "pronunciation": "pronunciation guide here",
  "example": "an example sentence using the word",
  "example_translation": "translation of the example sentence",
  "part_of_speech": "noun/verb/adjective/etc"
}`;

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${process.env.GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0.3, maxOutputTokens: 500 },
        }),
      }
    );

    const data = await res.json();
    const text = data.candidates?.[0]?.content?.parts?.[0]?.text ?? "";
    const clean = text.replace(/```json|```/g, "").trim();
    const result = JSON.parse(clean);
    return NextResponse.json(result);
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Translation failed. Try again." }, { status: 500 });
  }
}
'@

# ── app/api/ai/generate-deck/route.ts ────────────────────────────
New-Item -ItemType Directory -Force -Path "app\api\ai\generate-deck" | Out-Null
Set-Content "app\api\ai\generate-deck\route.ts" @'
import { NextResponse } from "next/server";
import { requireAuth } from "@/lib/supabase-server";

export async function POST(req: Request) {
  try {
    await requireAuth();
    const { topic, count, language } = await req.json();

    if (!topic || typeof topic !== "string") {
      return NextResponse.json({ error: "Topic is required." }, { status: 400 });
    }

    const cardCount = Math.min(Number(count) || 10, 20);

    const prompt = `You are a flashcard expert. Generate exactly ${cardCount} flashcards about "${topic.slice(0, 200)}".
${language ? `The cards should be in ${language}.` : ""}

Respond ONLY with a valid JSON array, no markdown, no extra text:
[
  {
    "front": "question or term",
    "back": "answer or definition",
    "hint": "optional memory hint"
  }
]

Make the cards educational, clear, and progressively build knowledge about the topic.`;

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${process.env.GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0.7, maxOutputTokens: 2000 },
        }),
      }
    );

    const data = await res.json();
    const text = data.candidates?.[0]?.content?.parts?.[0]?.text ?? "";
    const clean = text.replace(/```json|```/g, "").trim();
    const cards = JSON.parse(clean);

    if (!Array.isArray(cards)) throw new Error("Invalid response");
    return NextResponse.json({ cards: cards.slice(0, 20) });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Generation failed. Try again." }, { status: 500 });
  }
}
'@

# ── app/api/ai/hint/route.ts ─────────────────────────────────────
New-Item -ItemType Directory -Force -Path "app\api\ai\hint" | Out-Null
Set-Content "app\api\ai\hint\route.ts" @'
import { NextResponse } from "next/server";
import { requireAuth } from "@/lib/supabase-server";

export async function POST(req: Request) {
  try {
    await requireAuth();
    const { front, back } = await req.json();

    if (!front || !back) {
      return NextResponse.json({ error: "Front and back are required." }, { status: 400 });
    }

    const prompt = `Create a short, clever memory hint (max 15 words) to help remember this flashcard:
Front: "${front.slice(0, 200)}"
Back: "${back.slice(0, 200)}"

Respond ONLY with the hint text, nothing else. No quotes, no explanation.`;

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${process.env.GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0.8, maxOutputTokens: 100 },
        }),
      }
    );

    const data = await res.json();
    const hint = data.candidates?.[0]?.content?.parts?.[0]?.text?.trim() ?? "";
    return NextResponse.json({ hint });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Hint generation failed." }, { status: 500 });
  }
}
'@

# ── components/AITranslator.tsx ──────────────────────────────────
Set-Content "components\AITranslator.tsx" @'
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

const LANGUAGES = ["English", "French", "Spanish", "Japanese", "Chinese", "Korean", "German", "Khmer"];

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
    setLoading(true); setError(""); setResult(null); setSuccess(false);
    const res = await fetch("/api/ai/translate", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ word: word.trim(), targetLanguage: targetLang }),
    });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setLoading(false); return; }
    setResult(data); setLoading(false);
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
        hint: result.pronunciation ? `Pronunciation: ${result.pronunciation}` : "",
      }),
    });
    if (res.ok) {
      setSuccess(true);
      onAdded();
      setTimeout(() => { setSuccess(false); setResult(null); setWord(""); }, 2000);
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
              <Sparkles size={16} className="text-purple-600 dark:text-purple-400" />
            </div>
            <h3 className="font-semibold text-gray-900 dark:text-white">AI Translator</h3>
          </div>
          <button onClick={onClose}><X size={20} className="text-gray-400 hover:text-gray-600 dark:hover:text-slate-200" /></button>
        </div>

        <div className="p-5 space-y-4">
          {/* Input */}
          <div className="flex gap-2">
            <input
              value={word}
              onChange={e => setWord(e.target.value.slice(0, 200))}
              onKeyDown={e => e.key === "Enter" && translate()}
              placeholder="Type a word or phrase..."
              className="flex-1 px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-purple-500 outline-none text-sm"
            />
            <select
              value={targetLang}
              onChange={e => setTargetLang(e.target.value)}
              className="px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-purple-500 outline-none text-sm"
            >
              {LANGUAGES.map(l => <option key={l}>{l}</option>)}
            </select>
          </div>

          <button
            onClick={translate}
            disabled={loading || !word.trim()}
            className="w-full bg-purple-600 hover:bg-purple-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
          >
            {loading ? <><Loader2 size={16} className="animate-spin" /> Translating...</> : <><Sparkles size={16} /> Translate</>}
          </button>

          {error && <div className="text-red-600 text-sm bg-red-50 dark:bg-red-900/20 px-4 py-3 rounded-xl">{error}</div>}

          {/* Result */}
          {result && (
            <div className="bg-gray-50 dark:bg-slate-700/50 rounded-xl p-4 space-y-3">
              <div className="flex items-start justify-between">
                <div>
                  <p className="text-lg font-bold text-gray-900 dark:text-white">{result.word}</p>
                  <p className="text-xs text-gray-400">{result.part_of_speech} · {result.pronunciation}</p>
                </div>
                <p className="text-lg font-semibold text-purple-600 dark:text-purple-400">{result.translation}</p>
              </div>
              <div className="border-t border-gray-200 dark:border-slate-600 pt-3">
                <p className="text-sm text-gray-600 dark:text-slate-300 italic">"{result.example}"</p>
                <p className="text-xs text-gray-400 mt-1">{result.example_translation}</p>
              </div>

              {success ? (
                <div className="text-center py-2 text-green-600 font-medium">✅ Added to flashcards!</div>
              ) : (
                <button
                  onClick={addToFlashcard}
                  disabled={adding}
                  className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
                >
                  {adding ? <Loader2 size={16} className="animate-spin" /> : <Plus size={16} />}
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
'@

# ── components/AIDeckGenerator.tsx ──────────────────────────────
Set-Content "components\AIDeckGenerator.tsx" @'
"use client";
import { useState } from "react";
import { X, Sparkles, Loader2, Plus, Check } from "lucide-react";

interface GeneratedCard { front: string; back: string; hint: string; }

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
  const [loading, setLoading] = useState(false);
  const [adding, setAdding] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState(false);

  const generate = async () => {
    if (!topic.trim()) return;
    setLoading(true); setError(""); setCards([]); setSelected(new Set()); setSuccess(false);
    const res = await fetch("/api/ai/generate-deck", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ topic: topic.trim(), count, language }),
    });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setLoading(false); return; }
    setCards(data.cards);
    setSelected(new Set(data.cards.map((_: any, i: number) => i)));
    setLoading(false);
  };

  const toggleCard = (i: number) => {
    setSelected(prev => {
      const next = new Set(prev);
      next.has(i) ? next.delete(i) : next.add(i);
      return next;
    });
  };

  const addSelected = async () => {
    if (selected.size === 0) return;
    setAdding(true);
    const toAdd = cards.filter((_, i) => selected.has(i)).map(c => ({
      deck_id: deckId,
      front: c.front.slice(0, 500),
      back: c.back.slice(0, 1000),
      hint: c.hint?.slice(0, 200) || null,
    }));

    let added = 0;
    for (const card of toAdd) {
      const res = await fetch("/api/cards", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(card),
      });
      if (res.ok) added++;
    }

    setSuccess(true);
    onAdded();
    setTimeout(() => { onClose(); }, 2000);
    setAdding(false);
  };

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 w-full max-w-lg shadow-xl max-h-[90vh] flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between p-5 border-b border-gray-200 dark:border-slate-700 flex-shrink-0">
          <div className="flex items-center gap-2">
            <div className="w-8 h-8 bg-indigo-100 dark:bg-indigo-900/30 rounded-lg flex items-center justify-center">
              <Sparkles size={16} className="text-indigo-600 dark:text-indigo-400" />
            </div>
            <h3 className="font-semibold text-gray-900 dark:text-white">AI Deck Generator</h3>
          </div>
          <button onClick={onClose}><X size={20} className="text-gray-400 hover:text-gray-600 dark:hover:text-slate-200" /></button>
        </div>

        <div className="p-5 space-y-4 overflow-y-auto flex-1">
          {/* Topic input */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Topic *</label>
            <input
              value={topic}
              onChange={e => setTopic(e.target.value.slice(0, 200))}
              onKeyDown={e => e.key === "Enter" && generate()}
              placeholder="e.g. Spanish food vocabulary, Python basics..."
              className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Number of cards</label>
              <select
                value={count}
                onChange={e => setCount(Number(e.target.value))}
                className="w-full px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
              >
                {[5,10,15,20].map(n => <option key={n} value={n}>{n} cards</option>)}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Language (optional)</label>
              <input
                value={language}
                onChange={e => setLanguage(e.target.value.slice(0, 50))}
                placeholder="e.g. French"
                className="w-full px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-xl bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none text-sm"
              />
            </div>
          </div>

          <button
            onClick={generate}
            disabled={loading || !topic.trim()}
            className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
          >
            {loading ? <><Loader2 size={16} className="animate-spin" /> Generating...</> : <><Sparkles size={16} /> Generate Cards</>}
          </button>

          {error && <div className="text-red-600 text-sm bg-red-50 dark:bg-red-900/20 px-4 py-3 rounded-xl">{error}</div>}

          {/* Generated cards */}
          {cards.length > 0 && (
            <div>
              <div className="flex items-center justify-between mb-3">
                <p className="text-sm font-medium text-gray-700 dark:text-slate-300">{selected.size} of {cards.length} selected</p>
                <div className="flex gap-2">
                  <button onClick={() => setSelected(new Set(cards.map((_,i) => i)))} className="text-xs text-indigo-600 hover:underline">All</button>
                  <button onClick={() => setSelected(new Set())} className="text-xs text-gray-500 hover:underline">None</button>
                </div>
              </div>
              <div className="space-y-2 max-h-48 overflow-y-auto">
                {cards.map((card, i) => (
                  <div
                    key={i}
                    onClick={() => toggleCard(i)}
                    className={`p-3 rounded-xl border cursor-pointer transition ${selected.has(i) ? "border-indigo-400 bg-indigo-50 dark:bg-indigo-900/20" : "border-gray-200 dark:border-slate-600 bg-gray-50 dark:bg-slate-700/50 opacity-50"}`}
                  >
                    <div className="flex items-start gap-2">
                      <div className={`w-5 h-5 rounded-full border-2 flex-shrink-0 mt-0.5 flex items-center justify-center ${selected.has(i) ? "bg-indigo-600 border-indigo-600" : "border-gray-300"}`}>
                        {selected.has(i) && <Check size={12} className="text-white" />}
                      </div>
                      <div className="min-w-0">
                        <p className="text-sm font-medium text-gray-900 dark:text-white truncate">{card.front}</p>
                        <p className="text-xs text-gray-500 dark:text-slate-400 truncate">{card.back}</p>
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}

          {success && (
            <div className="text-center py-3 text-green-600 font-medium">✅ Cards added to your deck!</div>
          )}
        </div>

        {cards.length > 0 && !success && (
          <div className="p-5 border-t border-gray-200 dark:border-slate-700 flex-shrink-0">
            <button
              onClick={addSelected}
              disabled={adding || selected.size === 0}
              className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2"
            >
              {adding ? <Loader2 size={16} className="animate-spin" /> : <Plus size={16} />}
              Add {selected.size} Cards to Deck
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
'@

# ── Update app/decks/[id]/page.tsx with AI buttons ───────────────
Set-Content -LiteralPath "app\decks\[id]\page.tsx" @'
"use client";
import { useEffect, useState, useCallback } from "react";
import { useParams, useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import ImportCSV from "@/components/ImportCSV";
import AITranslator from "@/components/AITranslator";
import AIDeckGenerator from "@/components/AIDeckGenerator";
import { createClient } from "@/lib/supabase-browser";
import type { Deck, Card } from "@/types";
import { Plus, Pencil, Trash2, BookOpen, Download, Upload, Sparkles, Languages } from "lucide-react";

export default function DeckDetailPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [deck, setDeck] = useState<Deck | null>(null);
  const [cards, setCards] = useState<Card[]>([]);
  const [loading, setLoading] = useState(true);
  const [showAddCard, setShowAddCard] = useState(false);
  const [showImport, setShowImport] = useState(false);
  const [showTranslator, setShowTranslator] = useState(false);
  const [showGenerator, setShowGenerator] = useState(false);
  const [front, setFront] = useState(""); const [back, setBack] = useState(""); const [hint, setHint] = useState("");
  const [adding, setAdding] = useState(false); const [error, setError] = useState("");
  const [generatingHint, setGeneratingHint] = useState(false);

  const fetchData = useCallback(async () => {
    const supabase = createClient();
    const [deckRes, cardsRes] = await Promise.all([
      supabase.from("decks").select("*").eq("id", id).single(),
      supabase.from("cards").select("*").eq("deck_id", id).order("created_at", { ascending: false }),
    ]);
    if (deckRes.error) { router.push("/decks"); return; }
    setDeck(deckRes.data); setCards(cardsRes.data ?? []); setLoading(false);
  }, [id, router]);

  useEffect(() => { fetchData(); }, [fetchData]);

  const generateHint = async () => {
    if (!front.trim() || !back.trim()) { setError("Enter front and back first to generate a hint."); return; }
    setGeneratingHint(true);
    const res = await fetch("/api/ai/hint", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ front: front.trim(), back: back.trim() }),
    });
    const data = await res.json();
    if (res.ok && data.hint) setHint(data.hint);
    setGeneratingHint(false);
  };

  const addCard = async (e: React.FormEvent) => {
    e.preventDefault(); setError("");
    if (!front.trim() || !back.trim()) { setError("Front and back are required."); return; }
    setAdding(true);
    const res = await fetch("/api/cards", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ deck_id: id, front: front.trim(), back: back.trim(), hint: hint.trim() })
    });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setAdding(false); return; }
    setCards(prev => [data, ...prev]); setFront(""); setBack(""); setHint(""); setShowAddCard(false); setAdding(false);
  };

  const deleteCard = async (cardId: string) => {
    if (!confirm("Delete this card?")) return;
    await fetch(`/api/cards/${cardId}`, { method: "DELETE" });
    setCards(prev => prev.filter(c => c.id !== cardId));
  };

  const exportCSV = () => {
    const rows = [["Front","Back","Hint"], ...cards.map(c => [c.front, c.back, c.hint ?? ""])];
    const csv = rows.map(r => r.map(cell => `"${cell.replace(/"/g,'""')}"`).join(",")).join("\n");
    const a = Object.assign(document.createElement("a"), {
      href: URL.createObjectURL(new Blob([csv], { type: "text/csv" })),
      download: `${deck?.name ?? "deck"}.csv`
    });
    a.click();
  };

  if (loading) return (
    <div className="min-h-screen flex items-center justify-center">
      <div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full"/>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-4xl mx-auto px-4 py-6">

        {/* Deck header */}
        <div className="mb-6">
          <div className="flex items-center gap-3 mb-4">
            <div className="w-12 h-12 rounded-xl flex-shrink-0" style={{ backgroundColor: deck?.color }}/>
            <div>
              <h1 className="text-xl font-bold text-gray-900 dark:text-white leading-tight">{deck?.name}</h1>
              {deck?.description && <p className="text-gray-500 text-sm mt-0.5 line-clamp-1">{deck.description}</p>}
              <p className="text-gray-400 text-xs mt-0.5">{cards.length} cards</p>
            </div>
          </div>

          {/* Action buttons grid */}
          <div className="grid grid-cols-2 sm:grid-cols-3 gap-2 mb-2">
            <button onClick={() => router.push(`/decks/${id}/study`)}
              className="flex items-center justify-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95">
              <BookOpen size={16}/> Study
            </button>
            <button onClick={() => setShowGenerator(true)}
              className="flex items-center justify-center gap-2 bg-purple-600 hover:bg-purple-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95">
              <Sparkles size={16}/> AI Generate
            </button>
            <button onClick={() => setShowTranslator(true)}
              className="flex items-center justify-center gap-2 bg-emerald-600 hover:bg-emerald-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95">
              <Languages size={16}/> AI Translate
            </button>
          </div>
          <div className="grid grid-cols-3 gap-2">
            <button onClick={() => router.push(`/decks/${id}/edit`)}
              className="flex items-center justify-center gap-2 bg-white dark:bg-slate-800 hover:bg-gray-50 dark:hover:bg-slate-700 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-xl transition active:scale-95">
              <Pencil size={15}/> Edit
            </button>
            <button onClick={() => setShowImport(true)}
              className="flex items-center justify-center gap-2 bg-white dark:bg-slate-800 hover:bg-gray-50 dark:hover:bg-slate-700 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-xl transition active:scale-95">
              <Upload size={15}/> Import
            </button>
            <button onClick={exportCSV}
              className="flex items-center justify-center gap-2 bg-white dark:bg-slate-800 hover:bg-gray-50 dark:hover:bg-slate-700 border border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-xl transition active:scale-95">
              <Download size={15}/> Export
            </button>
          </div>
        </div>

        {/* Add card form */}
        <div className="mb-6">
          {showAddCard ? (
            <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5">
              <h3 className="font-semibold text-gray-900 dark:text-white mb-4">Add New Card</h3>
              <form onSubmit={addCard} className="space-y-3">
                {error && <div className="text-red-600 text-sm bg-red-50 dark:bg-red-900/20 px-3 py-2 rounded-lg">{error}</div>}
                <div>
                  <label className="block text-xs font-medium text-gray-600 dark:text-slate-400 mb-1">Front *</label>
                  <textarea value={front} onChange={e => setFront(e.target.value.slice(0,500))} rows={3}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none resize-none"
                    placeholder="Question or term..."/>
                </div>
                <div>
                  <label className="block text-xs font-medium text-gray-600 dark:text-slate-400 mb-1">Back *</label>
                  <textarea value={back} onChange={e => setBack(e.target.value.slice(0,1000))} rows={3}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none resize-none"
                    placeholder="Answer or definition..."/>
                </div>
                <div>
                  <div className="flex items-center justify-between mb-1">
                    <label className="block text-xs font-medium text-gray-600 dark:text-slate-400">Hint (optional)</label>
                    <button type="button" onClick={generateHint} disabled={generatingHint}
                      className="flex items-center gap-1 text-xs text-purple-600 hover:text-purple-700 disabled:opacity-50">
                      <Sparkles size={12}/> {generatingHint ? "Generating..." : "AI Hint"}
                    </button>
                  </div>
                  <input value={hint} onChange={e => setHint(e.target.value.slice(0,200))}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none"
                    placeholder="Memory hint..."/>
                </div>
                <div className="flex gap-2 justify-end pt-1">
                  <button type="button" onClick={() => setShowAddCard(false)}
                    className="px-4 py-2 text-sm text-gray-600 dark:text-slate-400 hover:bg-gray-100 dark:hover:bg-slate-700 rounded-lg transition">Cancel</button>
                  <button type="submit" disabled={adding}
                    className="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white text-sm font-medium rounded-lg transition">
                    {adding ? "Adding..." : "Add Card"}
                  </button>
                </div>
              </form>
            </div>
          ) : (
            <button onClick={() => setShowAddCard(true)}
              className="flex items-center justify-center gap-2 w-full py-3 border-2 border-dashed border-gray-300 dark:border-slate-600 rounded-xl text-gray-500 dark:text-slate-400 hover:border-indigo-400 hover:text-indigo-500 transition active:scale-95">
              <Plus size={18}/> Add a card
            </button>
          )}
        </div>

        {/* Modals */}
        {showImport && <ImportCSV deckId={id} onClose={() => setShowImport(false)} onImported={fetchData}/>}
        {showTranslator && <AITranslator deckId={id} onClose={() => setShowTranslator(false)} onAdded={fetchData}/>}
        {showGenerator && <AIDeckGenerator deckId={id} onClose={() => setShowGenerator(false)} onAdded={fetchData}/>}

        {/* Cards list */}
        {cards.length === 0 ? (
          <div className="text-center py-12 text-gray-500 dark:text-slate-400">
            No cards yet. Add your first one above or use AI to generate!
          </div>
        ) : (
          <div className="space-y-3">
            {cards.map(card => (
              <div key={card.id} className="bg-white dark:bg-slate-800 rounded-xl border border-gray-200 dark:border-slate-700 p-4 group hover:shadow-sm transition">
                <div className="flex items-start gap-3">
                  <div className="flex-1 min-w-0">
                    <p className="text-xs font-medium text-gray-400 dark:text-slate-500 mb-0.5">Front</p>
                    <p className="text-gray-900 dark:text-white text-sm mb-2 break-words">{card.front}</p>
                    <p className="text-xs font-medium text-gray-400 dark:text-slate-500 mb-0.5">Back</p>
                    <p className="text-gray-600 dark:text-slate-300 text-sm break-words">{card.back}</p>
                  </div>
                  <div className="flex flex-col items-center gap-2 flex-shrink-0">
                    <span className="text-xs text-gray-400">
                      {card.total_reviews > 0 ? `${Math.round((card.correct_reviews/card.total_reviews)*100)}%` : "New"}
                    </span>
                    <button onClick={() => deleteCard(card.id)}
                      className="p-1.5 rounded-lg hover:bg-red-50 dark:hover:bg-red-900/20 text-gray-400 hover:text-red-500 transition">
                      <Trash2 size={15}/>
                    </button>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </main>
    </div>
  );
}
'@

Write-Host ""
Write-Host "✅ AI features added!" -ForegroundColor Green
Write-Host ""
Write-Host "Features added:" -ForegroundColor Yellow
Write-Host "  - AI Translate: translate any word + auto-add to flashcard" -ForegroundColor White
Write-Host "  - AI Generate: generate full decks from any topic" -ForegroundColor White
Write-Host "  - AI Hint: auto-generate memory hints for cards" -ForegroundColor White
Write-Host ""
Write-Host "Run: git add . && git commit -m 'feat: add Gemini AI features' && git push" -ForegroundColor Cyan