// SupabaseConfig.swift
// Sudoku Plus
//
// Supabase project credentials.
// Replace the placeholder values with your real project URL and anon key
// from: https://supabase.com/dashboard → your project → Settings → API
//
// IMPORTANT: The anon key is safe to ship in the app — it's designed to be
// public. Supabase Row Level Security (RLS) policies control what each user
// can actually read or write.

import Foundation

enum SupabaseConfig {
    /// Your project URL, e.g. "https://abcdefgh.supabase.co"
    static let projectURL = "https://zyatgdninsqarpvbvbtj.supabase.co"

    /// Your project's anon/public key
    static let anonKey = "sb_publishable_5SL9GH-l2qzpm1o2D5B7qw_MZe17b-T"
}

// ─────────────────────────────────────────────────────────
// MARK: - Supabase SQL Schema
// ─────────────────────────────────────────────────────────
//
// Run this SQL in your Supabase dashboard → SQL Editor before launching.
// (Dashboard → SQL Editor → New query → paste → Run)
//
// ─────────────────────────────────────────────────────────
//
// -- 1. Profiles table (extends Supabase auth.users)
// create table public.profiles (
//   id          uuid references auth.users(id) on delete cascade primary key,
//   display_name text,
//   avatar_url  text,
//   created_at  timestamptz default now()
// );
//
// -- Auto-create a profile row when a new user signs up
// create or replace function public.handle_new_user()
// returns trigger language plpgsql security definer as $$
// begin
//   insert into public.profiles (id, display_name)
//   values (new.id, new.raw_user_meta_data->>'full_name');
//   return new;
// end;
// $$;
// create trigger on_auth_user_created
//   after insert on auth.users
//   for each row execute procedure public.handle_new_user();
//
// -- 2. Completed puzzles
// create table public.completed_puzzles (
//   id           uuid default gen_random_uuid() primary key,
//   user_id      uuid references auth.users(id) on delete cascade not null,
//   puzzle_id    text not null,
//   variant      text not null,
//   difficulty   text not null,
//   completed_at timestamptz not null,
//   elapsed_secs int not null,
//   mistake_count int not null default 0,
//   was_daily    boolean not null default false,
//   unique(user_id, puzzle_id)
// );
//
// -- 3. Streaks
// create table public.streaks (
//   user_id        uuid references auth.users(id) on delete cascade primary key,
//   streak_data    jsonb not null default '{}'::jsonb,
//   updated_at     timestamptz default now()
// );
//
// -- 4. Row Level Security — users can only see/edit their own data
// alter table public.profiles         enable row level security;
// alter table public.completed_puzzles enable row level security;
// alter table public.streaks           enable row level security;
//
// create policy "Own profile" on public.profiles
//   for all using (auth.uid() = id);
//
// create policy "Own completions" on public.completed_puzzles
//   for all using (auth.uid() = user_id);
//
// create policy "Own streaks" on public.streaks
//   for all using (auth.uid() = user_id);