import { createClient } from "@/lib/supabase-server";
import { redirect } from "next/navigation";
import Navbar from "@/components/Navbar";
import Link from "next/link";
import { Flame, Clock, BookOpen, TrendingUp, Plus } from "lucide-react";

export default async function DashboardPage() {
  const supabase = createClient();
  const {
    data: { session },
  } = await supabase.auth.getSession();
  if (!session) redirect("/login");
  const uid = session.user.id;
  const today = new Date().toISOString();

  const [profileRes, decksRes, dueRes, sessionsRes] = await Promise.all([
    supabase.from("profiles").select("*").eq("id", uid).single(),
    supabase
      .from("decks")
      .select("*")
      .eq("user_id", uid)
      .order("updated_at", { ascending: false })
      .limit(6),
    supabase
      .from("cards")
      .select("id")
      .eq("user_id", uid)
      .lte("due_date", today),
    supabase
      .from("study_sessions")
      .select("cards_studied,cards_correct")
      .eq("user_id", uid)
      .limit(14),
  ]);

  const profile = profileRes.data;
  const decks = decksRes.data ?? [];
  const dueCount = dueRes.data?.length ?? 0;
  const sessions = sessionsRes.data ?? [];
  const totalStudied = sessions.reduce((a, s) => a + s.cards_studied, 0);
  const totalCorrect = sessions.reduce((a, s) => a + s.cards_correct, 0);
  const retention =
    totalStudied > 0 ? Math.round((totalCorrect / totalStudied) * 100) : 0;
  const hour = new Date().getHours();
  const greeting = hour < 12 ? "morning" : hour < 17 ? "afternoon" : "evening";

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={session.user} />
      <main className="max-w-6xl mx-auto px-4 py-6 animate-fade-in pb-28">
        {/* Header */}
        <div className="mb-6">
          <h1 className="text-xl sm:text-2xl font-bold text-gray-900 dark:text-white">
            Good {greeting},{" "}
            {profile?.display_name ?? session.user.email?.split("@")[0]}! 👋
          </h1>
          <p className="text-gray-500 dark:text-slate-400 mt-1 text-sm">
            Here is your learning overview.
          </p>
        </div>

        {/* Stats */}
        <div className="grid grid-cols-2 md:grid-cols-4 gap-3 mb-6">
          {[
            {
              icon: <Flame className="text-orange-500 streak-icon" size={20} />,
              label: "Day Streak",
              value: profile?.streak_count ?? 0,
            },
            {
              icon: <Clock className="text-indigo-500" size={20} />,
              label: "Due Today",
              value: dueCount,
              highlight: dueCount > 0,
            },
            {
              icon: <BookOpen className="text-green-500" size={20} />,
              label: "Total Decks",
              value: decks.length,
            },
            {
              icon: <TrendingUp className="text-blue-500" size={20} />,
              label: "Retention",
              value: `${retention}%`,
            },
          ].map((s, i) => (
            <div
              key={i}
              className={`bg-white dark:bg-slate-800 rounded-2xl border p-4 ${s.highlight ? "border-indigo-300 dark:border-indigo-700" : "border-gray-200 dark:border-slate-700"}`}
            >
              <div className="flex items-center gap-2 mb-1">
                {s.icon}
                <span className="text-xs text-gray-500 dark:text-slate-400">
                  {s.label}
                </span>
              </div>
              <p
                className={`text-xl sm:text-2xl font-bold ${s.highlight ? "text-indigo-600" : "text-gray-900 dark:text-white"}`}
              >
                {s.value}
              </p>
            </div>
          ))}
        </div>

        {/* Due banner */}
        {dueCount > 0 && (
          <div className="bg-indigo-600 rounded-2xl p-5 mb-6 flex items-center justify-between gap-4">
            <div>
              <p className="text-indigo-100 text-xs font-medium">
                Cards waiting for review
              </p>
              <p className="text-white text-2xl font-bold mt-0.5">
                {dueCount} cards due
              </p>
            </div>
            <Link
              href="/decks"
              className="flex-shrink-0 bg-white text-indigo-600 font-semibold px-4 py-2 rounded-xl hover:bg-indigo-50 transition text-sm"
            >
              Study Now →
            </Link>
          </div>
        )}

        {/* Decks */}
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-base sm:text-lg font-semibold text-gray-900 dark:text-white">
            Your Decks
          </h2>
          <div className="flex gap-2">
            <Link
              href="/decks/new"
              className="flex items-center gap-1 bg-indigo-600 hover:bg-indigo-700 text-white text-xs sm:text-sm font-medium px-3 py-2 rounded-lg transition"
            >
              <Plus size={14} /> New
            </Link>
            <Link
              href="/decks"
              className="text-xs sm:text-sm text-indigo-600 dark:text-indigo-400 hover:underline py-2 px-1"
            >
              View all
            </Link>
          </div>
        </div>

        {decks.length === 0 ? (
          <div className="text-center py-12 bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700">
            <div className="text-4xl mb-3">🃏</div>
            <p className="text-gray-500 dark:text-slate-400 text-sm font-medium mb-4">
              No decks yet. Create your first one!
            </p>
            <Link
              href="/decks/new"
              className="inline-block bg-indigo-600 text-white font-medium px-5 py-2.5 rounded-lg hover:bg-indigo-700 transition text-sm"
            >
              Create Deck
            </Link>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
            {decks.map((deck) => (
              <Link
                key={deck.id}
                href={`/decks/${deck.id}`}
                prefetch={true}
                className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-4 hover:shadow-md transition-all hover:-translate-y-0.5 group active:scale-98"
              >
                <div className="flex items-center gap-3 mb-2">
                  <div
                    className="w-9 h-9 rounded-xl flex-shrink-0"
                    style={{ backgroundColor: deck.color }}
                  />
                  <h3 className="font-semibold text-gray-900 dark:text-white truncate text-sm group-hover:text-indigo-600 transition">
                    {deck.name}
                  </h3>
                </div>
                <p className="text-xs text-gray-500 dark:text-slate-400">
                  {deck.card_count} card{deck.card_count !== 1 ? "s" : ""}
                </p>
              </Link>
            ))}
          </div>
        )}
      </main>
    </div>
  );
}
