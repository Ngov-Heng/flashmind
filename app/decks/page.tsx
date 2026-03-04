import { createClient } from "@/lib/supabase-server";
import { redirect } from "next/navigation";
import Navbar from "@/components/Navbar";
import Link from "next/link";
import { Plus } from "lucide-react";

export default async function DecksPage() {
  const supabase = createClient();
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) redirect("/login");
  const today = new Date().toISOString();
  const { data: decks } = await supabase.from("decks").select("*").eq("user_id", session.user.id).order("updated_at", { ascending: false });
  const { data: dueCounts } = await supabase.from("cards").select("deck_id").eq("user_id", session.user.id).lte("due_date", today);
  const dueMap: Record<string, number> = {};
  dueCounts?.forEach(c => { dueMap[c.deck_id] = (dueMap[c.deck_id] ?? 0) + 1; });

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={session.user}/>
      <main className="max-w-5xl mx-auto px-4 py-8">
        <div className="flex items-center justify-between mb-6">
          <h1 className="text-2xl font-bold text-gray-900 dark:text-white">My Decks</h1>
          <Link href="/decks/new" className="flex items-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white font-medium px-4 py-2.5 rounded-lg transition"><Plus size={18}/>New Deck</Link>
        </div>
        {(!decks || decks.length === 0) ? (
          <div className="text-center py-20 bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700">
            <div className="text-6xl mb-4">🃏</div>
            <p className="text-xl font-semibold text-gray-700 dark:text-slate-200 mb-2">No decks yet</p>
            <Link href="/decks/new" className="bg-indigo-600 text-white font-medium px-6 py-3 rounded-lg hover:bg-indigo-700 transition">Create First Deck</Link>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            {decks.map(deck => {
              const due = dueMap[deck.id] ?? 0;
              return (
                <div key={deck.id} className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 overflow-hidden hover:shadow-md transition-all hover:-translate-y-0.5">
                  <div className="h-2" style={{ backgroundColor: deck.color }}/>
                  <div className="p-5">
                    <h3 className="font-semibold text-gray-900 dark:text-white text-lg mb-1 truncate">{deck.name}</h3>
                    {deck.description && <p className="text-sm text-gray-500 dark:text-slate-400 mb-3 line-clamp-2">{deck.description}</p>}
                    <div className="flex items-center justify-between mt-3">
                      <span className="text-sm text-gray-500 dark:text-slate-400">{deck.card_count} cards</span>
                      {due > 0 && <span className="text-xs bg-indigo-100 dark:bg-indigo-900/40 text-indigo-600 dark:text-indigo-300 font-semibold px-2 py-1 rounded-full">{due} due</span>}
                    </div>
                    <div className="flex gap-2 mt-4">
                      <Link href={`/decks/${deck.id}/study`} className="flex-1 text-center bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-medium py-2 rounded-lg transition">Study</Link>
                      <Link href={`/decks/${deck.id}`} className="flex-1 text-center bg-gray-100 dark:bg-slate-700 hover:bg-gray-200 dark:hover:bg-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-lg transition">Manage</Link>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </main>
    </div>
  );
}
