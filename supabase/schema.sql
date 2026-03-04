CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT NOT NULL,
  display_name TEXT CHECK (char_length(display_name) <= 50),
  streak_count INT DEFAULT 0,
  last_studied_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE decks (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  name TEXT NOT NULL CHECK (char_length(name) BETWEEN 1 AND 100),
  description TEXT CHECK (char_length(description) <= 500),
  color TEXT DEFAULT '#6366f1' CHECK (color ~ '^#[0-9a-fA-F]{6}$'),
  card_count INT DEFAULT 0 CHECK (card_count >= 0),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE cards (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  deck_id UUID REFERENCES decks(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  front TEXT NOT NULL CHECK (char_length(front) BETWEEN 1 AND 500),
  back TEXT NOT NULL CHECK (char_length(back) BETWEEN 1 AND 1000),
  hint TEXT CHECK (char_length(hint) <= 200),
  ease_factor FLOAT DEFAULT 2.5 CHECK (ease_factor >= 1.3),
  interval_days INT DEFAULT 1 CHECK (interval_days >= 1),
  repetitions INT DEFAULT 0 CHECK (repetitions >= 0),
  due_date TIMESTAMPTZ DEFAULT NOW(),
  total_reviews INT DEFAULT 0,
  correct_reviews INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE study_sessions (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  deck_id UUID REFERENCES decks(id) ON DELETE CASCADE NOT NULL,
  cards_studied INT DEFAULT 0,
  cards_correct INT DEFAULT 0,
  duration_seconds INT DEFAULT 0,
  completed_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE study_logs (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  card_id UUID REFERENCES cards(id) ON DELETE CASCADE NOT NULL,
  deck_id UUID REFERENCES decks(id) ON DELETE CASCADE NOT NULL,
  rating INT NOT NULL CHECK (rating >= 0 AND rating <= 3),
  reviewed_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE profiles       ENABLE ROW LEVEL SECURITY;
ALTER TABLE decks          ENABLE ROW LEVEL SECURITY;
ALTER TABLE cards          ENABLE ROW LEVEL SECURITY;
ALTER TABLE study_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE study_logs     ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Own profile select" ON profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Own profile insert" ON profiles FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "Own profile update" ON profiles FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Own decks select" ON decks FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own decks insert" ON decks FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Own decks update" ON decks FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Own decks delete" ON decks FOR DELETE USING (auth.uid() = user_id);

CREATE POLICY "Own cards select" ON cards FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own cards insert" ON cards FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Own cards update" ON cards FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Own cards delete" ON cards FOR DELETE USING (auth.uid() = user_id);

CREATE POLICY "Own sessions select" ON study_sessions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own sessions insert" ON study_sessions FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Own logs select" ON study_logs FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own logs insert" ON study_logs FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, email) VALUES (NEW.id, NEW.email) ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE FUNCTION public.update_deck_card_count()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE decks SET card_count = card_count + 1, updated_at = NOW() WHERE id = NEW.deck_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE decks SET card_count = GREATEST(card_count - 1, 0), updated_at = NOW() WHERE id = OLD.deck_id;
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_card_change
  AFTER INSERT OR DELETE ON cards FOR EACH ROW EXECUTE FUNCTION public.update_deck_card_count();

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$ BEGIN NEW.updated_at = NOW(); RETURN NEW; END; $$ LANGUAGE plpgsql;

CREATE TRIGGER decks_updated_at BEFORE UPDATE ON decks FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER cards_updated_at BEFORE UPDATE ON cards FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_decks_user_id ON decks(user_id);
CREATE INDEX idx_cards_deck_id ON cards(deck_id);
CREATE INDEX idx_cards_user_id ON cards(user_id);
CREATE INDEX idx_cards_due_date ON cards(due_date);
CREATE INDEX idx_study_logs_user_id ON study_logs(user_id, reviewed_at DESC);
CREATE INDEX idx_study_sessions_user_id ON study_sessions(user_id, completed_at DESC);
