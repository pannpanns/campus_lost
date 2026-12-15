-- =============================================================================
-- CampusLost — Skema Database Supabase, RLS Policies & Atomic RPCs
-- Jalankan skrip ini di Supabase SQL Editor (Project Baru)
-- =============================================================================

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. TABEL INTI (5 Tabel)
-- -----------------------------------------------------------------------------

-- 1.1 Profiles (Identitas pengguna & peran)
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  nim text not null unique check (nim ~ '^[0-9]{6,20}$'),
  full_name text not null check (char_length(trim(full_name)) >= 3),
  faculty_major text not null check (char_length(trim(faculty_major)) >= 2),
  role text not null default 'student' check (role in ('student', 'admin')),
  created_at timestamptz not null default now()
);

-- 1.2 Reports (Laporan kehilangan & temuan — hanya data publik)
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  client_draft_id text unique,
  user_id uuid not null references public.profiles (id) on delete cascade,
  type text not null check (type in ('lost', 'found')),
  category text not null check (char_length(trim(category)) >= 2),
  title text not null check (char_length(trim(title)) >= 3),
  public_description text not null check (char_length(trim(public_description)) >= 5),
  area_name text not null check (char_length(trim(area_name)) >= 2),
  latitude double precision,
  longitude double precision,
  event_date date not null,
  public_photo_url text,
  status text not null check (
    (type = 'found' and status in ('pending_pos', 'received', 'published', 'claimed', 'handed_over', 'rejected'))
    or
    (type = 'lost' and status in ('open', 'resolved'))
  ),
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_reports_type_status on public.reports (type, status);
create index if not exists idx_reports_category_area on public.reports (category, area_name);
create index if not exists idx_reports_user_id on public.reports (user_id);

-- 1.3 Report Private Details (Ciri rahasia & foto asli penemu — terpisah dari publik)
create table if not exists public.report_private_details (
  report_id uuid primary key references public.reports (id) on delete cascade,
  secret_clue text not null check (char_length(trim(secret_clue)) >= 3),
  original_photo_url text,
  created_at timestamptz not null default now()
);

-- 1.4 Claims (Pengajuan kepemilikan terhadap barang temuan)
create table if not exists public.claims (
  id uuid primary key default gen_random_uuid(),
  found_report_id uuid not null references public.reports (id) on delete cascade,
  lost_report_id uuid references public.reports (id) on delete set null,
  claimant_id uuid not null references public.profiles (id) on delete cascade,
  claimed_clue text not null check (char_length(trim(claimed_clue)) >= 3),
  proof_photo_url text,
  additional_note text,
  additional_proof_photo_url text,
  additional_proof_submitted_at timestamptz,
  status text not null default 'pending' check (
    status in ('pending', 'need_more_proof', 'approved', 'rejected', 'completed')
  ),
  admin_note text,
  pickup_code text unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Keputusan D1: 1 akun mahasiswa maksimal 1 klaim per barang temuan
  constraint uq_claims_found_claimant unique (found_report_id, claimant_id)
);

-- Hanya 1 klaim yang boleh disetujui ('approved') atau selesai ('completed') per barang temuan
create unique index if not exists idx_one_winning_claim_per_report
  on public.claims (found_report_id)
  where status in ('approved', 'completed');

create index if not exists idx_claims_claimant_id on public.claims (claimant_id);
create index if not exists idx_claims_status on public.claims (status);

-- 1.5 Handovers (Bukti pencatatan serah terima fisik di pos)
create table if not exists public.handovers (
  id uuid primary key default gen_random_uuid(),
  claim_id uuid not null unique references public.claims (id) on delete restrict,
  found_report_id uuid not null unique references public.reports (id) on delete restrict,
  admin_id uuid not null references public.profiles (id) on delete restrict,
  receiver_name text not null check (char_length(trim(receiver_name)) >= 3),
  receiver_nim text not null check (receiver_nim ~ '^[0-9]{6,20}$'),
  handed_over_at timestamptz not null default now(),
  notes text
);

-- -----------------------------------------------------------------------------
-- 2. TRIGGER UPDATED_AT & HELPER FUNCTIONS
-- -----------------------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_reports_updated_at on public.reports;
create trigger trg_reports_updated_at
  before update on public.reports
  for each row execute function public.set_updated_at();

drop trigger if exists trg_claims_updated_at on public.claims;
create trigger trg_claims_updated_at
  before update on public.claims
  for each row execute function public.set_updated_at();

-- Helper SECURITY DEFINER untuk menghindari rekursi RLS pada tabel profiles
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

-- -----------------------------------------------------------------------------
-- 3. ROW LEVEL SECURITY (RLS) POLICIES
-- -----------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.reports enable row level security;
alter table public.report_private_details enable row level security;
alter table public.claims enable row level security;
alter table public.handovers enable row level security;

-- 3.1 Policies: profiles
drop policy if exists "profiles_select_own_or_admin" on public.profiles;
create policy "profiles_select_own_or_admin"
  on public.profiles for select
  to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_insert_student_self" on public.profiles;
create policy "profiles_insert_student_self"
  on public.profiles for insert
  to authenticated
  with check (id = auth.uid() and role = 'student');

drop policy if exists "profiles_update_own_student" on public.profiles;
create policy "profiles_update_own_student"
  on public.profiles for update
  to authenticated
  using (id = auth.uid())
  with check (id = auth.uid() and role = 'student');

-- 3.2 Policies: reports
drop policy if exists "reports_select_catalog_or_own_or_admin" on public.reports;
create policy "reports_select_catalog_or_own_or_admin"
  on public.reports for select
  to authenticated
  using (
    (type = 'found' and status = 'published')
    or user_id = auth.uid()
    or public.is_admin()
    or exists (
      select 1 from public.claims c
      where c.found_report_id = reports.id and c.claimant_id = auth.uid()
    )
  );

drop policy if exists "reports_insert_own" on public.reports;
create policy "reports_insert_own"
  on public.reports for insert
  to authenticated
  with check (
    user_id = auth.uid()
    and (
      (type = 'found' and status = 'pending_pos')
      or (type = 'lost' and status = 'open')
    )
  );

-- Keputusan D1 + Review #1:
-- Laporan temuan hanya boleh diubah/dihapus saat pending_pos.
-- Laporan kehilangan hanya boleh diubah/dihapus saat open DAN belum pernah dipakai pada klaim mana pun.
drop policy if exists "reports_update_own_before_pos" on public.reports;
create policy "reports_update_own_before_pos"
  on public.reports for update
  to authenticated
  using (
    user_id = auth.uid()
    and (
      (type = 'found' and status = 'pending_pos')
      or (
        type = 'lost'
        and status = 'open'
        and not exists (
          select 1 from public.claims c
          where c.lost_report_id = reports.id
        )
      )
    )
  )
  with check (
    user_id = auth.uid()
    and (
      (type = 'found' and status = 'pending_pos')
      or (
        type = 'lost'
        and status = 'open'
        and not exists (
          select 1 from public.claims c
          where c.lost_report_id = reports.id
        )
      )
    )
  );

drop policy if exists "reports_delete_own_before_pos" on public.reports;
create policy "reports_delete_own_before_pos"
  on public.reports for delete
  to authenticated
  using (
    user_id = auth.uid()
    and (
      (type = 'found' and status = 'pending_pos')
      or (
        type = 'lost'
        and status = 'open'
        and not exists (
          select 1 from public.claims c
          where c.lost_report_id = reports.id
        )
      )
    )
  );

drop policy if exists "reports_update_admin" on public.reports;
create policy "reports_update_admin"
  on public.reports for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 3.3 Policies: report_private_details (Sangat privat: hanya penemu & admin)
drop policy if exists "private_details_select_owner_or_admin" on public.report_private_details;
create policy "private_details_select_owner_or_admin"
  on public.report_private_details for select
  to authenticated
  using (
    public.is_admin()
    or exists (
      select 1 from public.reports r
      where r.id = report_private_details.report_id
        and r.user_id = auth.uid()
    )
  );

drop policy if exists "private_details_insert_owner" on public.report_private_details;
create policy "private_details_insert_owner"
  on public.report_private_details for insert
  to authenticated
  with check (
    exists (
      select 1 from public.reports r
      where r.id = report_private_details.report_id
        and r.user_id = auth.uid()
        and r.type = 'found'
        and r.status = 'pending_pos'
    )
  );

drop policy if exists "private_details_update_owner_before_pos" on public.report_private_details;
create policy "private_details_update_owner_before_pos"
  on public.report_private_details for update
  to authenticated
  using (
    exists (
      select 1 from public.reports r
      where r.id = report_private_details.report_id
        and r.user_id = auth.uid()
        and r.status = 'pending_pos'
    )
  )
  with check (
    exists (
      select 1 from public.reports r
      where r.id = report_private_details.report_id
        and r.user_id = auth.uid()
        and r.status = 'pending_pos'
    )
  );

-- 3.4 Policies: claims
drop policy if exists "claims_select_own_or_admin" on public.claims;
create policy "claims_select_own_or_admin"
  on public.claims for select
  to authenticated
  using (claimant_id = auth.uid() or public.is_admin());

-- Review #1: Jika lost_report_id diisi, wajib menunjuk laporan kehilangan (lost, open) milik pengaju sendiri
drop policy if exists "claims_insert_student_on_published" on public.claims;
create policy "claims_insert_student_on_published"
  on public.claims for insert
  to authenticated
  with check (
    claimant_id = auth.uid()
    and status = 'pending'
    and exists (
      select 1 from public.reports r
      where r.id = claims.found_report_id
        and r.type = 'found'
        and r.status = 'published'
        and r.user_id <> auth.uid()
    )
    and (
      claims.lost_report_id is null
      or exists (
        select 1 from public.reports lr
        where lr.id = claims.lost_report_id
          and lr.user_id = auth.uid()
          and lr.type = 'lost'
          and lr.status = 'open'
      )
    )
  );

-- Review #2: Tidak ada policy UPDATE langsung untuk mahasiswa pada claims.
-- Penambahan bukti saat status need_more_proof wajib lewat RPC submit_additional_claim_proof()
-- agar claimed_clue, proof_photo_url, admin_note, dan pickup_code tidak dapat diubah.
drop policy if exists "claims_update_own_need_more_proof" on public.claims;

drop policy if exists "claims_update_admin" on public.claims;
create policy "claims_update_admin"
  on public.claims for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 3.5 Policies: handovers
drop policy if exists "handovers_select_owner_or_admin" on public.handovers;
create policy "handovers_select_owner_or_admin"
  on public.handovers for select
  to authenticated
  using (
    public.is_admin()
    or exists (
      select 1 from public.claims c
      where c.id = handovers.claim_id
        and c.claimant_id = auth.uid()
    )
  );

drop policy if exists "handovers_insert_admin_only" on public.handovers;
create policy "handovers_insert_admin_only"
  on public.handovers for insert
  to authenticated
  with check (public.is_admin() and admin_id = auth.uid());

-- -----------------------------------------------------------------------------
-- 4. ATOMIC RPC FUNCTIONS (MAHASISWA & ADMIN)
-- -----------------------------------------------------------------------------

-- 4.0 Simpan laporan temuan + ciri rahasia secara atomik & idempotent (Layar 05 & 06)
create or replace function public.create_found_report_with_secret(
  p_client_draft_id text,
  p_category text,
  p_title text,
  p_public_description text,
  p_area_name text,
  p_latitude double precision,
  p_longitude double precision,
  p_event_date date,
  p_secret_clue text,
  p_original_photo_url text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_existing_id uuid;
  v_report_id uuid;
begin
  if v_uid is null then
    raise exception 'Pengguna harus login terlebih dahulu.';
  end if;

  if p_original_photo_url is null or char_length(trim(p_original_photo_url)) = 0 then
    raise exception 'Foto asli barang temuan wajib dilampirkan.';
  end if;

  if p_secret_clue is null or char_length(trim(p_secret_clue)) < 3 then
    raise exception 'Ciri rahasia minimal 3 karakter.';
  end if;

  -- Idempotency check untuk kirim ulang draf SQLite
  if p_client_draft_id is not null and char_length(trim(p_client_draft_id)) > 0 then
    select id into v_existing_id
    from public.reports
    where client_draft_id = trim(p_client_draft_id)
      and user_id = v_uid;

    if v_existing_id is not null then
      return v_existing_id;
    end if;
  end if;

  insert into public.reports (
    client_draft_id,
    user_id,
    type,
    category,
    title,
    public_description,
    area_name,
    latitude,
    longitude,
    event_date,
    public_photo_url,
    status
  ) values (
    nullif(trim(p_client_draft_id), ''),
    v_uid,
    'found',
    trim(p_category),
    trim(p_title),
    trim(p_public_description),
    trim(p_area_name),
    p_latitude,
    p_longitude,
    p_event_date,
    null, -- Foto publik baru diisi Admin setelah moderasi di Layar 13
    'pending_pos'
  )
  returning id into v_report_id;

  insert into public.report_private_details (
    report_id,
    secret_clue,
    original_photo_url
  ) values (
    v_report_id,
    trim(p_secret_clue),
    trim(p_original_photo_url)
  );

  return v_report_id;
end;
$$;

-- 4.1 Minta tambahan bukti klaim (khusus Admin, maks. 1 kali per klaim) (Layar 14)
create or replace function public.request_more_claim_proof(
  p_claim_id uuid,
  p_admin_note text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_claim record;
begin
  if not public.is_admin() then
    raise exception 'Hanya admin yang boleh meminta bukti tambahan.';
  end if;

  if p_admin_note is null or char_length(trim(p_admin_note)) < 3 then
    raise exception 'Tulis keterangan bukti tambahan yang diminta (min. 3 karakter).';
  end if;

  select id, status, additional_proof_submitted_at
    into v_claim
  from public.claims
  where id = p_claim_id
  for update;

  if v_claim.id is null or v_claim.status <> 'pending' then
    raise exception 'Klaim tidak ditemukan atau tidak sedang menunggu pemeriksaan.';
  end if;

  if v_claim.additional_proof_submitted_at is not null then
    raise exception 'Permintaan bukti tambahan hanya diperbolehkan maksimal 1 kali per klaim.';
  end if;

  update public.claims
  set status = 'need_more_proof',
      admin_note = trim(p_admin_note)
  where id = p_claim_id;
end;
$$;

-- 4.2 Tambah bukti susulan saat status need_more_proof (maks. 1x, tanpa menimpa bukti awal) (Layar 11)
create or replace function public.submit_additional_claim_proof(
  p_claim_id uuid,
  p_additional_note text default null,
  p_additional_proof_photo_url text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_claim record;
  v_note text := nullif(trim(coalesce(p_additional_note, '')), '');
  v_photo text := nullif(trim(coalesce(p_additional_proof_photo_url, '')), '');
begin
  if v_uid is null then
    raise exception 'Pengguna harus login terlebih dahulu.';
  end if;

  if v_note is null and v_photo is null then
    raise exception 'Isi catatan tambahan atau unggah foto bukti susulan.';
  end if;

  select id, claimant_id, status, additional_proof_submitted_at
    into v_claim
  from public.claims
  where id = p_claim_id
  for update;

  if v_claim.id is null or v_claim.claimant_id <> v_uid then
    raise exception 'Klaim tidak ditemukan atau bukan milik Anda.';
  end if;

  if v_claim.status <> 'need_more_proof' then
    raise exception 'Bukti tambahan hanya dapat dikirim saat status klaim Perlu Bukti.';
  end if;

  if v_claim.additional_proof_submitted_at is not null then
    raise exception 'Bukti tambahan untuk klaim ini sudah pernah dikirim.';
  end if;

  -- Pertahankan claimed_clue & proof_photo_url awal; simpan bukti susulan sekali & kembalikan ke pending
  update public.claims
  set additional_note = v_note,
      additional_proof_photo_url = v_photo,
      additional_proof_submitted_at = now(),
      status = 'pending'
  where id = p_claim_id;
end;
$$;

-- 4.3 Setujui 1 klaim secara eksklusif, buat pickup_code, tolak klaim lain (Layar 14)
create or replace function public.approve_claim_exclusively(
  p_claim_id uuid,
  p_admin_note text default null
)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_found_report_id uuid;
  v_pickup_code text;
begin
  if not public.is_admin() then
    raise exception 'Hanya admin yang boleh menyetujui klaim.';
  end if;

  select found_report_id
    into v_found_report_id
  from public.claims
  where id = p_claim_id
    and status in ('pending', 'need_more_proof')
  for update;

  if v_found_report_id is null then
    raise exception 'Klaim tidak ditemukan atau tidak dalam status menunggu pemeriksaan.';
  end if;

  -- Generate kode referensi pengambilan unik (misal: CL-8F3A21)
  v_pickup_code := 'CL-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));

  -- Setujui klaim terpilih
  update public.claims
  set status = 'approved',
      admin_note = coalesce(p_admin_note, 'Klaim disetujui. Silakan ambil barang di pos dengan membawa KTM.'),
      pickup_code = v_pickup_code
  where id = p_claim_id;

  -- Otomatis tolak klaim lain pada barang yang sama
  update public.claims
  set status = 'rejected',
      admin_note = 'Barang telah disetujui untuk pemilik lain.'
  where found_report_id = v_found_report_id
    and id <> p_claim_id
    and status in ('pending', 'need_more_proof');

  -- Ubah status laporan temuan menjadi claimed (keluar dari katalog aktif)
  update public.reports
  set status = 'claimed'
  where id = v_found_report_id;

  return v_pickup_code;
end;
$$;

-- 4.4 Catat serah terima fisik secara atomik (Layar 15)
create or replace function public.complete_handover(
  p_claim_id uuid,
  p_receiver_name text,
  p_receiver_nim text,
  p_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_claim record;
  v_handover_id uuid;
begin
  if not public.is_admin() then
    raise exception 'Hanya admin yang boleh mencatat serah terima.';
  end if;

  select id, found_report_id, lost_report_id, status
    into v_claim
  from public.claims
  where id = p_claim_id
  for update;

  if v_claim.id is null or v_claim.status <> 'approved' then
    raise exception 'Klaim tidak valid atau belum berstatus disetujui.';
  end if;

  insert into public.handovers (
    claim_id, found_report_id, admin_id, receiver_name, receiver_nim, notes
  ) values (
    v_claim.id, v_claim.found_report_id, auth.uid(), trim(p_receiver_name), trim(p_receiver_nim), p_notes
  )
  returning id into v_handover_id;

  update public.claims
  set status = 'completed'
  where id = v_claim.id;

  update public.reports
  set status = 'handed_over'
  where id = v_claim.found_report_id;

  if v_claim.lost_report_id is not null then
    update public.reports
    set status = 'resolved'
    where id = v_claim.lost_report_id;
  end if;

  return v_handover_id;
end;
$$;

grant execute on function public.create_found_report_with_secret(text, text, text, text, text, double precision, double precision, date, text, text) to authenticated;
grant execute on function public.request_more_claim_proof(uuid, text) to authenticated;
grant execute on function public.submit_additional_claim_proof(uuid, text, text) to authenticated;
grant execute on function public.approve_claim_exclusively(uuid, text) to authenticated;
grant execute on function public.complete_handover(uuid, text, text, text) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. STORAGE BUCKETS & ACCESS POLICIES (AKTIF)
-- -----------------------------------------------------------------------------
-- Bucket 1: public-item-photos (Public)
--   - found_public/<report_id>/* : Foto publik aman hasil moderasi Admin (Layar 13)
--   - lost/<user_id>/*           : Foto opsional laporan kehilangan (Layar 04)
-- Bucket 2: private-evidence (Privat — akses via Signed URL)
--   - found/<user_id>/*          : Foto asli penemu sejak awal (Layar 05 & 06)
--   - claims/<claimant_id>/*     : Foto bukti awal & bukti susulan klaim (Layar 10 & 11)

insert into storage.buckets (id, name, public)
values
  ('public-item-photos', 'public-item-photos', true),
  ('private-evidence', 'private-evidence', false)
on conflict (id) do nothing;

-- Policies untuk public-item-photos
drop policy if exists "public_item_photos_read" on storage.objects;
create policy "public_item_photos_read"
  on storage.objects for select
  using (bucket_id = 'public-item-photos');

drop policy if exists "public_item_photos_upload" on storage.objects;
create policy "public_item_photos_upload"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'public-item-photos'
    and (
      public.is_admin()
      or (
        (storage.foldername(name))[1] = 'lost'
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

drop policy if exists "public_item_photos_admin_manage" on storage.objects;
create policy "public_item_photos_admin_manage"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'public-item-photos' and public.is_admin())
  with check (bucket_id = 'public-item-photos' and public.is_admin());

drop policy if exists "public_item_photos_admin_delete" on storage.objects;
create policy "public_item_photos_admin_delete"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'public-item-photos' and public.is_admin());

-- Policies untuk private-evidence (hanya pemilik path atau Admin)
drop policy if exists "private_evidence_read_owner_or_admin" on storage.objects;
create policy "private_evidence_read_owner_or_admin"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'private-evidence'
    and (
      public.is_admin()
      or (
        (storage.foldername(name))[1] in ('found', 'claims')
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

drop policy if exists "private_evidence_upload_owner" on storage.objects;
create policy "private_evidence_upload_owner"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'private-evidence'
    and (storage.foldername(name))[1] in ('found', 'claims')
    and (storage.foldername(name))[2] = auth.uid()::text
  );

drop policy if exists "private_evidence_delete_owner_or_admin" on storage.objects;
create policy "private_evidence_delete_owner_or_admin"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'private-evidence'
    and (
      public.is_admin()
      or (
        (storage.foldername(name))[1] in ('found', 'claims')
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );
