export interface Profile {
  id: string;
  email: string;
  display_name: string | null;
  streak_count: number;
  last_studied_at: string | null;
  created_at: string;
}

export interface Deck {
  id: string;
  user_id: string;
  name: string;
  description: string | null;
  color: string;
  card_count: number;
  created_at: string;
  updated_at: string;
  due_count?: number;
}

export interface Card {
  id: string;
  deck_id: string;
  user_id: string;
  front: string;
  back: string;
  hint: string | null;
  ease_factor: number;
  interval_days: number;
  repetitions: number;
  due_date: string;
  total_reviews: number;
  correct_reviews: number;
  created_at: string;
  updated_at: string;
}

export interface StudySession {
  id: string;
  user_id: string;
  deck_id: string;
  cards_studied: number;
  cards_correct: number;
  duration_seconds: number;
  completed_at: string;
}

export interface StudyLog {
  id: string;
  user_id: string;
  card_id: string;
  deck_id: string;
  rating: 0 | 1 | 2 | 3;
  reviewed_at: string;
}

export interface SRSResult {
  ease_factor: number;
  interval_days: number;
  repetitions: number;
  due_date: string;
}

export type Rating = 0 | 1 | 2 | 3;

export const RatingLabel: Record<Rating, string> = {
  0: "Again",
  1: "Hard",
  2: "Good",
  3: "Easy",
};

// Use inline styles instead of Tailwind for guaranteed color rendering
export const RatingBg: Record<Rating, string> = {
  0: "#ef4444",
  1: "#f97316",
  2: "#22c55e",
  3: "#3b82f6",
};

export const RatingColor: Record<Rating, string> = {
  0: "bg-red-500 hover:bg-red-600",
  1: "bg-orange-500 hover:bg-orange-600",
  2: "bg-green-500 hover:bg-green-600",
  3: "bg-blue-500 hover:bg-blue-600",
};
