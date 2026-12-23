-- Clients have no access to the tables, only to the functions at the end.

create table public.shops (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  seq bigint not null default 0
);

create table public.members (
  user_id uuid primary key,
  shop_id uuid not null references public.shops,
  name text not null,
  role text not null check (role in ('owner', 'staff')),
  active boolean not null default true
);

create table public.join_codes (
  code text primary key,
  shop_id uuid not null references public.shops,
  name text not null,
  expires_at timestamptz not null,
  used_by uuid
);

create table public.devices (
  id uuid not null,
  shop_id uuid not null references public.shops,
  code text not null,
  last_seen timestamptz not null default now(),
  primary key (id, shop_id),
  unique (shop_id, code)
);

create table public.entries (
  id uuid primary key,
  shop_id uuid not null references public.shops,
  seq bigint not null,
  kind text not null,
  owner_only boolean not null,
  body jsonb not null,
  pushed_by uuid not null,
  device_id uuid not null,
  received_at timestamptz not null default now(),
  foreign key (device_id, shop_id) references public.devices (id, shop_id),
  unique (shop_id, seq)
);

create table public.batches (
  id uuid primary key,
  shop_id uuid not null references public.shops,
  medicine_id uuid not null
);

create table public.moves (
  entry_id uuid not null references public.entries,
  idx int not null,
  shop_id uuid not null references public.shops,
  batch_id uuid not null references public.batches,
  bucket text not null check (bucket in ('ok', 'damaged')),
  qty bigint not null check (qty <> 0),
  primary key (entry_id, idx)
);
create index on public.moves (shop_id, batch_id, bucket);

alter table public.shops enable row level security;
alter table public.members enable row level security;
alter table public.join_codes enable row level security;
alter table public.devices enable row level security;
alter table public.entries enable row level security;
alter table public.batches enable row level security;
alter table public.moves enable row level security;
revoke all on public.shops, public.members, public.join_codes, public.devices,
  public.entries, public.batches, public.moves from public, anon, authenticated;

create schema private;

create function private.member() returns public.members
language plpgsql stable security definer set search_path = '' as $$
declare m public.members;
begin
  select * into m from public.members where user_id = auth.uid();
  if m.user_id is null then raise exception 'not_member' using errcode = 'P0001'; end if;
  if not m.active then raise exception 'disabled' using errcode = 'P0001'; end if;
  return m;
end $$;

create function private.owner() returns public.members
language plpgsql stable security definer set search_path = '' as $$
declare m public.members := private.member();
begin
  if m.role <> 'owner' then raise exception 'owner_only' using errcode = 'P0001'; end if;
  return m;
end $$;

create function public.me() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare m public.members := private.member();
begin
  return jsonb_build_object('user_id', m.user_id, 'name', m.name, 'role', m.role,
    'shop_id', m.shop_id, 'shop', (select name from public.shops where id = m.shop_id));
end $$;

create function public.create_shop(p_shop text, p_name text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare s uuid;
begin
  if auth.uid() is null then raise exception 'not_signed_in'; end if;
  insert into public.shops (name) values (p_shop) returning id into s;
  insert into public.members (user_id, shop_id, name, role) values (auth.uid(), s, p_name, 'owner');
  return public.me();
end $$;

create function public.create_join_code(p_name text) returns text
language plpgsql security definer set search_path = '' as $$
declare m public.members := private.owner();
  c text := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
begin
  insert into public.join_codes values (c, m.shop_id, p_name, now() + interval '1 day', null);
  return c;
end $$;

create function public.join_shop(p_code text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare j public.join_codes;
begin
  if auth.uid() is null then raise exception 'not_signed_in'; end if;
  update public.join_codes set used_by = auth.uid()
    where code = upper(trim(p_code)) and used_by is null and expires_at > now()
    returning * into j;
  if j.code is null then raise exception 'bad_code'; end if;
  insert into public.members (user_id, shop_id, name, role)
    values (auth.uid(), j.shop_id, j.name, 'staff');
  return public.me();
end $$;

create function public.list_members() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare m public.members := private.owner();
begin
  return (select jsonb_agg(jsonb_build_object('user_id', user_id, 'name', name, 'role', role,
    'active', active) order by role, name) from public.members where shop_id = m.shop_id);
end $$;

create function public.set_member_active(p_user uuid, p_active boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare m public.members := private.owner();
begin
  update public.members set active = p_active
    where user_id = p_user and shop_id = m.shop_id and role = 'staff';
  if not found then raise exception 'not_staff'; end if;
end $$;

create function public.register_device(p_id uuid, p_mobile boolean) returns text
language plpgsql security definer set search_path = '' as $$
declare m public.members := private.member(); c text; prefix text := case when p_mobile then 'M' else 'C' end;
begin
  perform 1 from public.shops where id = m.shop_id for update;
  select code into c from public.devices where id = p_id and shop_id = m.shop_id;
  if c is null then
    select prefix || (count(*) + 1) into c from public.devices
      where shop_id = m.shop_id and code like prefix || '%';
    insert into public.devices (id, shop_id, code) values (p_id, m.shop_id, c);
  end if;
  return c;
end $$;

-- Stores one new entry. Raises if it breaks a stock rule.
create function private.store_entry(m public.members, p_device uuid, e jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare
  k text := e->>'kind';
  b jsonb := e->'body';
  s bigint;
  n int;
begin
  if k not in ('medicine', 'opening', 'purchase', 'cost', 'sale', 'return', 'adjust', 'alert') then
    raise exception 'bad_kind';
  end if;
  if m.role <> 'owner' then
    if k not in ('sale', 'return', 'alert') then raise exception 'owner_only'; end if;
    if b->>'author' is distinct from m.user_id::text then raise exception 'wrong_author'; end if;
  end if;

  update public.shops set seq = seq + 1 where id = m.shop_id returning seq into s;
  insert into public.entries (id, shop_id, seq, kind, owner_only, body, pushed_by, device_id)
    values ((e->>'id')::uuid, m.shop_id, s, k, k in ('cost', 'alert'), b, m.user_id, p_device);

  if k in ('opening', 'purchase') then
    insert into public.batches (id, shop_id, medicine_id)
      select (x->>'id')::uuid, m.shop_id, (x->>'medicine_id')::uuid
      from jsonb_array_elements(b->'batches') x;
  end if;

  if k in ('opening', 'purchase', 'sale', 'return', 'adjust') then
    if exists (select 1 from jsonb_array_elements(b->'moves') x
      where (k = 'sale' and ((x->>'qty')::bigint >= 0 or x->>'bucket' <> 'ok'))
         or (k in ('opening', 'purchase', 'return') and (x->>'qty')::bigint <= 0)
         or (k in ('opening', 'purchase') and x->>'bucket' <> 'ok')) then
      raise exception 'bad_quantity';
    end if;
    insert into public.moves (entry_id, idx, shop_id, batch_id, bucket, qty)
      select (e->>'id')::uuid, o, m.shop_id, t.id, x->>'bucket', (x->>'qty')::bigint
      from jsonb_array_elements(b->'moves') with ordinality a(x, o)
      join public.batches t on t.id = (x->>'batch_id')::uuid and t.shop_id = m.shop_id
        and t.medicine_id = (x->>'medicine_id')::uuid;
    get diagnostics n = row_count;
    if n = 0 or n <> jsonb_array_length(b->'moves') then raise exception 'unknown_batch'; end if;
  end if;
end $$;

-- Safe to repeat: an id that is already stored counts once.
create function public.push(p_device uuid, p_entries jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  m public.members := private.member();
  e jsonb;
  old public.entries;
  err text;
  num bigint;
  res jsonb := '[]';
begin
  -- Held to commit, so numbers become visible in order and pull cannot skip one.
  perform 1 from public.shops where id = m.shop_id for update;
  update public.devices set last_seen = now() where id = p_device and shop_id = m.shop_id;
  if not found then raise exception 'unknown_device'; end if;

  for e in select * from jsonb_array_elements(p_entries) loop
    err := null;
    select * into old from public.entries where id = (e->>'id')::uuid;
    if found then
      if old.shop_id <> m.shop_id or old.kind <> e->>'kind' or old.body <> e->'body' then
        err := 'id_reused';
      end if;
    else
      begin
        perform private.store_entry(m, p_device, e);
      -- Only faults in the entry itself; anything else fails the call and is retried.
      exception when raise_exception or data_exception or integrity_constraint_violation then
        err := sqlerrm;
      end;
    end if;
    num := (select seq from public.entries where id = (e->>'id')::uuid and err is null);
    res := res || jsonb_build_object('id', e->>'id', 'seq', num, 'error', err);
  end loop;
  return res;
end $$;

create function public.pull(p_after bigint, p_limit int default 500) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare m public.members := private.member(); rows jsonb; n int; last bigint;
begin
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'seq', seq, 'kind', kind, 'body', body)
      order by seq), '[]'), count(*), max(seq) into rows, n, last
    from (select * from public.entries where shop_id = m.shop_id and seq > p_after
      and (m.role = 'owner' or not owner_only) order by seq limit p_limit) t;
  return jsonb_build_object('entries', rows, 'more', n = p_limit, 'last',
    case when n = p_limit then last
      else greatest(p_after, (select seq from public.shops where id = m.shop_id)) end);
end $$;

create function public.stock_check() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare m public.members := private.member();
begin
  return jsonb_build_object('seq', (select seq from public.shops where id = m.shop_id),
    'stock', coalesce((select jsonb_object_agg(k, q) from (
      select batch_id || ':' || bucket k, sum(qty) q from public.moves
      where shop_id = m.shop_id group by 1 having sum(qty) <> 0) t), '{}'));
end $$;

revoke all on schema private from public;
revoke execute on all functions in schema private from public;
revoke execute on function public.me(), public.create_shop(text, text), public.create_join_code(text),
  public.join_shop(text), public.list_members(), public.set_member_active(uuid, boolean),
  public.register_device(uuid, boolean), public.push(uuid, jsonb), public.pull(bigint, int),
  public.stock_check() from public, anon;
grant execute on function public.me(), public.create_shop(text, text), public.create_join_code(text),
  public.join_shop(text), public.list_members(), public.set_member_active(uuid, boolean),
  public.register_device(uuid, boolean), public.push(uuid, jsonb), public.pull(bigint, int),
  public.stock_check() to authenticated;
