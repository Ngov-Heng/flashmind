"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";

const COLORS = ["#6366f1","#ec4899","#f59e0b","#10b981","#3b82f6","#ef4444","#8b5cf6","#06b6d4"];

export default function NewDeckPage() {
  const router = useRouter();
  const [name, setName] = useState(""); const [description, setDescription] = useState(""); const [color, setColor] = useState(COLORS[0]);
  const [loading, setLoading] = useState(false); const [error, setError] = useState("");
  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault(); setError("");
    if (!name.trim()) { setError("Deck name is required."); return; }
    setLoading(true);
    const res = await fetch("/api/decks", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ name: name.trim(), description: description.trim(), color }) });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setLoading(false); return; }
    router.push(`/decks/${data.id}`);
  };
  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-lg mx-auto px-4 py-10">
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white mb-6">Create New Deck</h1>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
          <form onSubmit={handleCreate} className="space-y-5">
            {error && <div className="bg-red-50 text-red-600 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Deck Name *</label>
              <input value={name} onChange={e => setName(e.target.value.slice(0,100))} required className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none" placeholder="e.g. Spanish Vocabulary"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Description</label>
              <textarea value={description} onChange={e => setDescription(e.target.value.slice(0,500))} rows={3} className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none resize-none" placeholder="Optional…"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">Color</label>
              <div className="flex gap-3 flex-wrap">
                {COLORS.map(c => <button key={c} type="button" onClick={() => setColor(c)} className="w-8 h-8 rounded-full transition-transform hover:scale-110" style={{ backgroundColor: c, outline: color===c ? `3px solid ${c}` : "none", outlineOffset: "2px" }}/>)}
              </div>
            </div>
            <div className="flex gap-3 pt-2">
              <button type="button" onClick={() => router.back()} className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 transition">Cancel</button>
              <button type="submit" disabled={loading} className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">{loading ? "Creating…" : "Create Deck"}</button>
            </div>
          </form>
        </div>
      </main>
    </div>
  );
}
