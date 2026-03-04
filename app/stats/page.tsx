import { createClient } from "@/lib/supabase-server";
import { redirect } from "next/navigation";
import Navbar from "@/components/Navbar";
import StatsChart from "@/components/StatsChart";

export default async function StatsPage() {
  const supabase = createClient();
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) redirect("/login");
  const uid = session.user.id;
  const [sessionsRes, cardsRes] = await Promise.all([
    supabase.from("study_sessions").select("*").eq("user_id", uid).order("completed_at", { ascending: false }).limit(30),
    supabase.from("cards").select("total_reviews,correct_reviews,ease_factor,repetitions").eq("user_id", uid),
  ]);
  const sessions = sessionsRes.data ?? [];
  const cards = cardsRes.data ?? [];
  const totalReviews = cards.reduce((a,c) => a+c.total_reviews, 0);
  const totalCorrect = cards.reduce((a,c) => a+c.correct_reviews, 0);
  const retention = totalReviews > 0 ? Math.round((totalCorrect/totalReviews)*100) : 0;
  const masteredCards = cards.filter(c => c.repetitions >= 5).length;
  const avgEF = cards.length > 0 ? (cards.reduce((a,c) => a+c.ease_factor,0)/cards.length).toFixed(2) : "—";
  const dayMap: Record<string, { studied: number; correct: number }> = {};
  for (let i=13; i>=0; i--) { const d=new Date(); d.setDate(d.getDate()-i); dayMap[d.toISOString().slice(0,10)]={studied:0,correct:0}; }
  sessions.forEach(s => { const k=s.completed_at.slice(0,10); if(dayMap[k]){dayMap[k].studied+=s.cards_studied;dayMap[k].correct+=s.cards_correct;} });
  const chartData = Object.entries(dayMap).map(([date,v]) => ({ date: new Date(date).toLocaleDateString("en-US",{month:"short",day:"numeric"}), studied: v.studied, correct: v.correct, retention: v.studied>0?Math.round((v.correct/v.studied)*100):0 }));

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={session.user}/>
      <main className="max-w-5xl mx-auto px-4 py-8">
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white mb-6">Your Stats</h1>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
          {[{label:"Total Reviews",value:totalReviews},{label:"Retention Rate",value:`${retention}%`},{label:"Cards Mastered",value:masteredCards},{label:"Avg. Ease Factor",value:avgEF}].map(s => (
            <div key={s.label} className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5">
              <p className="text-sm text-gray-500 dark:text-slate-400 mb-1">{s.label}</p>
              <p className="text-2xl font-bold text-gray-900 dark:text-white">{s.value}</p>
            </div>
          ))}
        </div>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6 mb-6">
          <h2 className="font-semibold text-gray-900 dark:text-white mb-4">14-Day Activity</h2>
          <StatsChart data={chartData}/>
        </div>
        {sessions.length > 0 && (
          <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
            <h2 className="font-semibold text-gray-900 dark:text-white mb-4">Recent Sessions</h2>
            <div className="space-y-3">
              {sessions.slice(0,10).map(s => (
                <div key={s.id} className="flex items-center justify-between py-2 border-b border-gray-100 dark:border-slate-700 last:border-0">
                  <div><p className="text-sm font-medium text-gray-900 dark:text-white">{s.cards_studied} cards</p><p className="text-xs text-gray-400">{new Date(s.completed_at).toLocaleDateString("en-US",{weekday:"short",month:"short",day:"numeric"})}</p></div>
                  <p className="text-sm font-semibold text-indigo-600">{s.cards_studied>0?Math.round((s.cards_correct/s.cards_studied)*100):0}%</p>
                </div>
              ))}
            </div>
          </div>
        )}
      </main>
    </div>
  );
}
