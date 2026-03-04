import type { SRSResult, Rating } from '@/types';

export function calculateSRS(rating: Rating, easeFactor: number, intervalDays: number, repetitions: number): SRSResult {
  let ef = easeFactor, interval = intervalDays, reps = repetitions;
  switch (rating) {
    case 0: interval = 1; reps = 0; ef = Math.max(1.3, ef - 0.2); break;
    case 1: interval = Math.max(1, Math.ceil(interval * 1.2)); ef = Math.max(1.3, ef - 0.15); reps += 1; break;
    case 2:
      if (reps === 0) interval = 1;
      else if (reps === 1) interval = 6;
      else interval = Math.ceil(interval * ef);
      reps += 1; break;
    case 3:
      if (reps === 0) interval = 4;
      else if (reps === 1) interval = 8;
      else interval = Math.ceil(interval * ef * 1.3);
      ef = Math.min(4.0, ef + 0.15); reps += 1; break;
  }
  const dueDate = new Date();
  dueDate.setDate(dueDate.getDate() + interval);
  return { ease_factor: Math.round(ef * 1000) / 1000, interval_days: interval, repetitions: reps, due_date: dueDate.toISOString() };
}
