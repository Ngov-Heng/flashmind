"use client";
import { useEffect, useState } from "react";
import { useParams, useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import DeckAvatarPicker from "@/components/DeckAvatarPicker";
import { createClient } from "@/lib/supabase-browser";

export default function EditDeckPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const [color, setColor] = useState("#6366f1");
  const [emoji, setEmoji] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    createClient().from("decks").select("*").eq("id", id).single().then(({ data, error }) => {
      if (error || !data) { router.push("/decks"); return; }
      setName(data.name);
      setDescription(data.description ?? "");
      setColor(data.color);
      setEmoji(data.emoji ?? null);
      setLoading(false);
    });
  }, [id, router]);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setError("");
    if (!name.trim()) { setError("Name required."); return; }
    setSaving(true);
    const res = await fetch(`/api/decks/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ name: name.trim(), description: description.trim(), color, emoji }),
    });
    if (!res.ok) { setError("Failed to save."); setSaving(false); return; }
    // Refresh server components so dashboard + deck page update instantly
    router.refresh();
    router.push(`/decks/${id}`);
  };

  const handleDelete = async () => {
    if (!confirm("Delete this deck and ALL its cards?")) return;
    await fetch(`/api/decks/${id}`, { method: "DELETE" });
    router.refresh();
    router.push("/decks");
  };

  if (loading) return (
    <div className="min-h-screen flex items-center justify-center">
      <div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full"/>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-lg mx-auto px-4 py-8 pb-28">
        <h1 className="text-xl font-bold text-gray-900 dark:text-white mb-6">Edit Deck</h1>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
          <form onSubmit={handleSave} className="space-y-5">
            {error && <div className="bg-red-50 text-red-600 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Name *</label>
              <input value={name} onChange={e => setName(e.target.value.slice(0,100))} required
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Description</label>
              <textarea value={description} onChange={e => setDescription(e.target.value.slice(0,500))} rows={2}
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none resize-none"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">Deck Cover</label>
              <DeckAvatarPicker
                currentEmoji={emoji}
                currentColor={color}
                onEmojiChange={setEmoji}
                onColorChange={setColor}
                onCoverChange={() => {}}
              />
            </div>
            <div className="flex gap-3 pt-2">
              <button type="button" onClick={() => router.back()}
                className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 transition">
                Cancel
              </button>
              <button type="submit" disabled={saving}
                className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">
                {saving ? "Saving..." : "Save"}
              </button>
            </div>
          </form>
          <div className="mt-6 pt-6 border-t border-gray-200 dark:border-slate-700">
            <button onClick={handleDelete}
              className="w-full py-2.5 rounded-lg bg-red-50 dark:bg-red-900/20 text-red-600 hover:bg-red-100 font-medium transition">
              🗑 Delete Deck
            </button>
          </div>
        </div>
      </main>
    </div>
  );
}
