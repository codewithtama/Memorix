-- Jalankan skrip ini di Supabase SQL Editor (https://supabase.com/dashboard)
-- untuk menyiapkan tabel `kartu` dan bucket Storage `memorix-photos`.

-- 1. Tabel metadata kartu kenangan
CREATE TABLE IF NOT EXISTS public.kartu (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  judul TEXT NOT NULL,
  catatan TEXT NOT NULL,
  tanggal TIMESTAMPTZ NOT NULL,
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  lokasi_nama TEXT,
  storage_path TEXT,
  storage_paths TEXT[] DEFAULT '{}',
  is_favorite BOOLEAN NOT NULL DEFAULT FALSE,
  kategori TEXT,
  suasana TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.kartu
  ADD COLUMN IF NOT EXISTS storage_paths TEXT[] DEFAULT '{}';
ALTER TABLE public.kartu
  ADD COLUMN IF NOT EXISTS is_favorite BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.kartu
  ADD COLUMN IF NOT EXISTS kategori TEXT;
ALTER TABLE public.kartu
  ADD COLUMN IF NOT EXISTS suasana TEXT;

CREATE INDEX IF NOT EXISTS idx_kartu_user_tanggal
  ON public.kartu (user_id, tanggal DESC);

-- 2. Berikan hak akses tabel ke role authenticated dan aktifkan Row Level Security (RLS)
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.kartu TO authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;

ALTER TABLE public.kartu ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own kartu" ON public.kartu;
CREATE POLICY "Users can view own kartu"
  ON public.kartu FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own kartu" ON public.kartu;
CREATE POLICY "Users can insert own kartu"
  ON public.kartu FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own kartu" ON public.kartu;
CREATE POLICY "Users can update own kartu"
  ON public.kartu FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete own kartu" ON public.kartu;
CREATE POLICY "Users can delete own kartu"
  ON public.kartu FOR DELETE
  USING (auth.uid() = user_id);

-- 3. Bucket Storage untuk cadangan foto kartu
INSERT INTO storage.buckets (id, name, public)
VALUES ('memorix-photos', 'memorix-photos', false)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Users can upload own photos" ON storage.objects;
CREATE POLICY "Users can upload own photos"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'memorix-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users can read own photos" ON storage.objects;
CREATE POLICY "Users can read own photos"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'memorix-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users can update own photos" ON storage.objects;
CREATE POLICY "Users can update own photos"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'memorix-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'memorix-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users can delete own photos" ON storage.objects;
CREATE POLICY "Users can delete own photos"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'memorix-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

NOTIFY pgrst, 'reload schema';
