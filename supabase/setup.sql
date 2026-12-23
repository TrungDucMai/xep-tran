-- Xếp Trận — cài đặt Supabase (bản có chủ phòng + thành viên).
-- SQL Editor → New query → dán toàn bộ → Run. Chạy lại nhiều lần vẫn an toàn và nâng cấp được từ bản cũ.

create table if not exists public.sessions (
  code        text primary key,
  state       jsonb not null,
  version     integer not null default 1,
  updated_at  timestamptz not null default now()
);
alter table public.sessions add column if not exists members jsonb not null default '[]'::jsonb; -- danh sách công khai: id, tên, vai trò
alter table public.sessions drop column if exists host_key;

-- Thành viên: khóa bí mật chỉ lưu dạng SHA-256, bảng này không ai đọc trực tiếp được
create table if not exists public.room_members (
  code         text not null references public.sessions(code) on delete cascade,
  member_id    uuid not null,
  secret_hash  text not null,
  name         text not null,
  role         text not null check (role in ('owner','manager','viewer')),
  joined_at    timestamptz not null default clock_timestamp(),
  left_at      timestamptz,
  primary key (code, member_id)
);
alter table public.room_members add column if not exists g text check (g in ('M','F')); -- giới tính, để tự thêm vào danh sách chơi
alter table public.room_members enable row level security;   -- không có policy = không ai truy cập trực tiếp

alter table public.sessions enable row level security;
drop policy if exists "doc phong" on public.sessions;
create policy "doc phong" on public.sessions for select to anon using (true);
drop policy if exists "tao phong" on public.sessions;        -- giờ chỉ tạo/sửa qua hàm bên dưới
drop policy if exists "cap nhat phong" on public.sessions;
drop function if exists public.save_session(text, text, integer, jsonb);
drop function if exists public.rotate_key(text, text, text);

create or replace function public._h(t text) returns text language sql immutable
as $$ select encode(sha256(convert_to(t, 'UTF8')), 'hex') $$;

create or replace function public._sync_members(p_code text) returns void
language sql security definer set search_path = public as $$
  update sessions set members = coalesce((
    select jsonb_agg(jsonb_build_object('id', member_id, 'name', name, 'role', role, 'g', g) order by joined_at)
      from room_members where code = p_code and left_at is null), '[]'::jsonb),
    updated_at = now()   -- vào phòng, đổi tên, đổi quyền cũng tính là phòng còn được dùng
   where code = p_code $$;

create or replace function public._auth(p_code text, p_member uuid, p_secret text) returns text
language plpgsql security definer set search_path = public as $$
declare v text;
begin
  select role into v from room_members
   where code = p_code and member_id = p_member and left_at is null and secret_hash = _h(p_secret);
  if v is null then raise exception 'not_member'; end if;
  return v;
end $$;

-- Người tạo phòng là chủ phòng
drop function if exists public.create_room(text, jsonb, uuid, text, text);
drop function if exists public.join_room(text, uuid, text, text);
create or replace function public.create_room(p_code text, p_state jsonb, p_member uuid, p_secret text, p_name text, p_g text default null)
returns text language plpgsql security definer set search_path = public as $$
begin
  if length(trim(p_name)) < 2 then raise exception 'bad_name'; end if;
  insert into sessions(code, state, version) values (p_code, p_state, 1);
  insert into room_members(code, member_id, secret_hash, name, role, g)
       values (p_code, p_member, _h(p_secret), left(trim(p_name), 24), 'owner', case when p_g in ('M','F') then p_g end);
  perform _sync_members(p_code);
  return 'owner';
end $$;

-- Vào phòng (hoặc vào lại, đổi tên). Phòng không còn chủ thì người vào trở thành chủ.
create or replace function public.join_room(p_code text, p_member uuid, p_secret text, p_name text, p_g text default null)
returns text language plpgsql security definer set search_path = public as $$
declare r room_members;
begin
  if length(trim(p_name)) < 2 then raise exception 'bad_name'; end if;
  if not exists (select 1 from sessions where code = p_code) then raise exception 'no_room'; end if;
  select * into r from room_members where code = p_code and member_id = p_member;
  if found then
    if r.secret_hash <> _h(p_secret) then raise exception 'bad_secret'; end if;
    update room_members set name = left(trim(p_name), 24), g = coalesce(case when p_g in ('M','F') then p_g end, g),
           joined_at = case when left_at is null then joined_at else clock_timestamp() end, left_at = null
     where code = p_code and member_id = p_member;
  else
    insert into room_members(code, member_id, secret_hash, name, role, g)
         values (p_code, p_member, _h(p_secret), left(trim(p_name), 24), 'viewer', case when p_g in ('M','F') then p_g end);
  end if;
  if not exists (select 1 from room_members where code = p_code and role = 'owner' and left_at is null) then
    update room_members set role = 'owner' where code = p_code and member_id = p_member;
  end if;
  perform _sync_members(p_code);
  return (select role from room_members where code = p_code and member_id = p_member);
end $$;

-- Lưu dữ liệu buổi: chỉ chủ phòng và người quản lý
create or replace function public.save_session(p_code text, p_member uuid, p_secret text, p_version integer, p_state jsonb)
returns integer language plpgsql security definer set search_path = public as $$
declare v integer;
begin
  if _auth(p_code, p_member, p_secret) not in ('owner', 'manager') then raise exception 'not_allowed'; end if;
  update sessions set state = p_state, version = version + 1, updated_at = now()
   where code = p_code and version = p_version returning version into v;
  return coalesce(v, -1);
end $$;

-- Chủ phòng đổi vai trò người khác; p_role = 'owner' là chuyển quyền chủ phòng (chủ cũ thành quản lý)
create or replace function public.set_role(p_code text, p_member uuid, p_secret text, p_target uuid, p_role text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if _auth(p_code, p_member, p_secret) <> 'owner' then raise exception 'not_owner'; end if;
  if p_target = p_member then raise exception 'self'; end if;
  if not exists (select 1 from room_members where code = p_code and member_id = p_target and left_at is null) then
    raise exception 'no_target'; end if;
  if p_role = 'owner' then
    update room_members set role = 'manager' where code = p_code and member_id = p_member;
    update room_members set role = 'owner'   where code = p_code and member_id = p_target;
  elsif p_role in ('manager', 'viewer') then
    update room_members set role = p_role where code = p_code and member_id = p_target;
  else raise exception 'bad_role'; end if;
  perform _sync_members(p_code);
end $$;

-- Rời phòng; nếu là chủ phòng thì quyền tự chuyển cho người vào sớm nhất còn lại (người thứ 2)
create or replace function public.leave_room(p_code text, p_member uuid, p_secret text)
returns void language plpgsql security definer set search_path = public as $$
declare v text;
begin
  v := _auth(p_code, p_member, p_secret);
  update room_members set left_at = now(), role = 'viewer' where code = p_code and member_id = p_member;
  if v = 'owner' then
    update room_members set role = 'owner'
     where code = p_code and member_id = (select member_id from room_members
                                            where code = p_code and left_at is null order by joined_at limit 1);
  end if;
  perform _sync_members(p_code);
end $$;

revoke all on function public._h(text), public._sync_members(text), public._auth(text, uuid, text) from public, anon, authenticated;
revoke all on function public.create_room(text, jsonb, uuid, text, text, text), public.join_room(text, uuid, text, text, text),
  public.save_session(text, uuid, text, integer, jsonb), public.set_role(text, uuid, text, uuid, text),
  public.leave_room(text, uuid, text) from public;
grant execute on function public.create_room(text, jsonb, uuid, text, text, text), public.join_room(text, uuid, text, text, text),
  public.save_session(text, uuid, text, integer, jsonb), public.set_role(text, uuid, text, uuid, text),
  public.leave_room(text, uuid, text) to anon;

do $$ begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'sessions') then
    alter publication supabase_realtime add table public.sessions;
  end if;
end $$;

-- Tự xóa phòng không có hoạt động nào trong 10 ngày, mỗi đêm 03:17 giờ Việt Nam (20:17 UTC).
-- Cần extension pg_cron (Supabase có sẵn; nếu lỗi, bật ở Database → Extensions → pg_cron).
create extension if not exists pg_cron;
select cron.unschedule(jobid) from cron.job where jobname = 'xoa-phong-khong-dung';
select cron.schedule('xoa-phong-khong-dung', '17 20 * * *',
  $$delete from public.sessions where updated_at < now() - interval '10 days'$$);
