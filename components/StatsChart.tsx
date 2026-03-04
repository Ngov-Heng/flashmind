"use client";
import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  ResponsiveContainer,
  LineChart,
  Line,
} from "recharts";

interface DataPoint {
  date: string;
  studied: number;
  correct: number;
  retention: number;
}

export default function StatsChart({ data }: { data: DataPoint[] }) {
  return (
    <div className="space-y-6">
      <div>
        <p className="text-sm text-gray-500 dark:text-slate-400 mb-3">
          Cards Studied Per Day
        </p>
        <ResponsiveContainer width="100%" height={160}>
          <BarChart data={data} margin={{ left: -20 }}>
            <XAxis
              dataKey="date"
              tick={{ fontSize: 11 }}
              tickLine={false}
              axisLine={false}
            />
            <YAxis tick={{ fontSize: 11 }} tickLine={false} axisLine={false} />
            <Tooltip
              contentStyle={{
                fontSize: 12,
                borderRadius: 8,
                border: "none",
                boxShadow: "0 4px 20px rgba(0,0,0,0.1)",
              }}
            />
            <Bar
              dataKey="studied"
              fill="#6366f1"
              radius={[4, 4, 0, 0]}
              name="Studied"
            />
            <Bar
              dataKey="correct"
              fill="#10b981"
              radius={[4, 4, 0, 0]}
              name="Correct"
            />
          </BarChart>
        </ResponsiveContainer>
      </div>
      <div>
        <p className="text-sm text-gray-500 dark:text-slate-400 mb-3">
          Retention Rate %
        </p>
        <ResponsiveContainer width="100%" height={120}>
          <LineChart data={data} margin={{ left: -20 }}>
            <XAxis
              dataKey="date"
              tick={{ fontSize: 11 }}
              tickLine={false}
              axisLine={false}
            />
            <YAxis
              tick={{ fontSize: 11 }}
              tickLine={false}
              axisLine={false}
              domain={[0, 100]}
            />
            <Tooltip
              formatter={(v: any) => `${v}%`}
              contentStyle={{ fontSize: 12, borderRadius: 8, border: "none" }}
            />
            <Line
              type="monotone"
              dataKey="retention"
              stroke="#6366f1"
              strokeWidth={2}
              dot={false}
              name="Retention %"
            />
          </LineChart>
        </ResponsiveContainer>
      </div>
    </div>
  );
}
