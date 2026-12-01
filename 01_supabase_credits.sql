-- ============ MUSIQUE IA : crédits + file d'attente ============
-- À coller dans Supabase > SQL Editor

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  credits int not null default 2 check (credits >= 0),  -- 2 crédits gratuits pour tester
  created_at timestamptz default now()
);

create table if not exists public.song_jobs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text,
  lyrics text not null,
  tags text not null,                 -- ex: "afro pop, kora, djembe, joyeux, female voice"
  status text not null default 'pending'
    check (status in ('pending','processing','done','failed')),
  audio_path text,
  error text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

alter table public.profiles enable row level security;
alter table public.song_jobs enable row level security;

create policy "voir son profil" on public.profiles
  for select using (auth.uid() = id);
create policy "voir ses chansons" on public.song_jobs
  for select using (auth.uid() = user_id);
-- Aucune policy insert/update : tout passe par les fonctions ci-dessous.

-- Profil créé automatiquement à l'inscription
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- L'app appelle cette fonction : retire 1 crédit + crée la demande
create or replace function public.request_song(p_title text, p_lyrics text, p_tags text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_id uuid;
begin
  if v_uid is null then raise exception 'non_connecte'; end if;
  update public.profiles set credits = credits - 1
    where id = v_uid and credits >= 1;
  if not found then raise exception 'credits_insuffisants'; end if;
  insert into public.song_jobs (user_id, title, lyrics, tags)
    values (v_uid, p_title, p_lyrics, p_tags) returning id into v_id;
  return v_id;
end $$;

-- Fonctions réservées au worker (service_role)
create or replace function public.claim_next_job()
returns setof public.song_jobs language plpgsql security definer set search_path = public as $$
begin
  return query
  update public.song_jobs set status = 'processing', updated_at = now()
  where id = (select id from public.song_jobs where status = 'pending'
              order by created_at for update skip locked limit 1)
  returning *;
end $$;

create or replace function public.complete_job(p_job uuid, p_path text)
returns void language sql security definer set search_path = public as $$
  update public.song_jobs set status='done', audio_path=p_path, updated_at=now() where id=p_job;
$$;

-- En cas d'échec : le crédit est remboursé
create or replace function public.fail_job(p_job uuid, p_err text)
returns void language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  update public.song_jobs set status='failed', error=left(p_err,500), updated_at=now()
    where id=p_job and status='processing' returning user_id into v_user;
  if v_user is not null then
    update public.profiles set credits = credits + 1 where id = v_user;
  end if;
end $$;

-- Pour ajouter des crédits après un paiement Orange Money / Moov Money confirmé
create or replace function public.add_credits(p_user uuid, p_amount int)
returns void language sql security definer set search_path = public as $$
  update public.profiles set credits = credits + p_amount where id = p_user;
$$;

revoke execute on function public.claim_next_job() from public, anon, authenticated;
revoke execute on function public.complete_job(uuid, text) from public, anon, authenticated;
revoke execute on function public.fail_job(uuid, text) from public, anon, authenticated;
revoke execute on function public.add_credits(uuid, int) from public, anon, authenticated;
grant execute on function public.claim_next_job() to service_role;
grant execute on function public.complete_job(uuid, text) to service_role;
grant execute on function public.fail_job(uuid, text) to service_role;
grant execute on function public.add_credits(uuid, int) to service_role;
grant execute on function public.request_song(text, text, text) to authenticated;

-- Stockage privé des chansons
insert into storage.buckets (id, name, public) values ('songs','songs', false)
  on conflict (id) do nothing;
create policy "ecouter ses chansons" on storage.objects
  for select to authenticated
  using (bucket_id = 'songs' and (storage.foldername(name))[1] = auth.uid()::text);

-- Mise à jour en direct de la liste des chansons dans l'app
alter publication supabase_realtime add table public.song_jobs;
