create extension if not exists pgcrypto;
create type public.app_role as enum ('chairman','vice_chairman','leader','member');
create type public.team_name as enum ('Research','Technical','Media','Relations','Logistics');
create table public.profiles(id uuid primary key references auth.users(id) on delete cascade,full_name text not null,access_code text not null unique,auth_email text not null unique,role public.app_role not null default 'member',team public.team_name,major text,position text,created_at timestamptz not null default now(),constraint profile_team_role check((role in ('chairman','vice_chairman') and team is null) or (role='leader' and team in ('Research','Technical','Media','Relations','Logistics')) or (role='member' and team in ('Research','Technical','Media','Relations'))));
create table public.tasks(id uuid primary key default gen_random_uuid(),title text not null,description text,team public.team_name not null,status text not null default 'To Do' check(status in ('To Do','In Progress','Submitted','Under Review','Completed','Delayed')),assignee_id uuid references public.profiles(id) on delete set null,created_by uuid not null references public.profiles(id),due_date date,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table public.projects(id uuid primary key default gen_random_uuid(),name text not null,description text,team public.team_name not null,status text not null default 'Planned',start_date date,due_date date,created_at timestamptz not null default now());
create table public.events(id uuid primary key default gen_random_uuid(),title text not null,description text,team public.team_name,starts_at timestamptz not null,location text,created_at timestamptz not null default now());
create table public.excuses(id uuid primary key default gen_random_uuid(),task_id uuid not null references public.tasks(id) on delete cascade,member_id uuid not null references public.profiles(id) on delete cascade,reason text not null,status text not null default 'Pending' check(status in ('Pending','Accepted','Rejected')),reviewed_by uuid references public.profiles(id),reviewed_at timestamptz,created_at timestamptz not null default now());
create table public.task_submissions(id uuid primary key default gen_random_uuid(),task_id uuid not null references public.tasks(id) on delete cascade,member_id uuid not null references public.profiles(id) on delete cascade,file_path text,note text,created_at timestamptz not null default now());
create or replace function public.is_exec() returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.profiles where id=auth.uid() and role in ('chairman','vice_chairman')) $$;
create or replace function public.can_access_team(target public.team_name) returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.profiles p where p.id=auth.uid() and (p.role in ('chairman','vice_chairman') or p.team=target or (target='Logistics' and p.role='leader'))) $$;
alter table public.profiles enable row level security;alter table public.tasks enable row level security;alter table public.projects enable row level security;alter table public.events enable row level security;alter table public.excuses enable row level security;alter table public.task_submissions enable row level security;
create or replace function public.my_team()
returns public.team_name language sql stable security definer set search_path=public
as $ select team from public.profiles where id=auth.uid() $;
create or replace function public.is_team_leader()
returns boolean language sql stable security definer set search_path=public
as $ select exists(select 1 from public.profiles where id=auth.uid() and role='leader') $;
create policy "profiles read scoped" on public.profiles for select to authenticated using(id=auth.uid() or public.is_exec() or team=public.my_team() or (public.is_team_leader() and role='leader'));
create policy "profiles update own nonprivileged fields" on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy "tasks read scoped" on public.tasks for select to authenticated using(public.can_access_team(team));
create policy "tasks create leaders" on public.tasks for insert to authenticated with check(public.can_access_team(team) and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader')));
create policy "tasks update scoped" on public.tasks for update to authenticated using(public.can_access_team(team) and (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader')) or assignee_id=auth.uid())) with check(public.can_access_team(team));
create policy "projects read scoped" on public.projects for select to authenticated using(public.can_access_team(team));
create policy "projects manage leaders" on public.projects for all to authenticated using(public.can_access_team(team) and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader'))) with check(public.can_access_team(team) and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader')));
create policy "events read scoped" on public.events for select to authenticated using(team is null or public.can_access_team(team));
create policy "events manage leaders" on public.events for all to authenticated using(exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader')) and (team is null or public.can_access_team(team))) with check(exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader')) and (team is null or public.can_access_team(team)));
create policy "excuses read own or leadership" on public.excuses for select to authenticated using(member_id=auth.uid() or exists(select 1 from public.tasks t where t.id=task_id and public.can_access_team(t.team) and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader'))));
create policy "excuses submit own assigned task" on public.excuses for insert to authenticated with check(member_id=auth.uid() and exists(select 1 from public.tasks t where t.id=task_id and t.assignee_id=auth.uid()));
create policy "excuses review leaders" on public.excuses for update to authenticated using(exists(select 1 from public.tasks t where t.id=task_id and public.can_access_team(t.team) and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('chairman','vice_chairman','leader'))));
create policy "submissions read scoped" on public.task_submissions for select to authenticated using(member_id=auth.uid() or exists(select 1 from public.tasks t where t.id=task_id and public.can_access_team(t.team)));
create policy "submissions add own assigned task" on public.task_submissions for insert to authenticated with check(member_id=auth.uid() and exists(select 1 from public.tasks t where t.id=task_id and t.assignee_id=auth.uid()));
grant select,update on public.profiles to authenticated;grant select,insert,update on public.tasks to authenticated;grant select,insert,update,delete on public.projects,public.events to authenticated;grant select,insert,update on public.excuses to authenticated;grant select,insert on public.task_submissions to authenticated;

-- Guard privileged profile attributes and member task updates at the database layer.
create or replace function public.protect_profile_privileges()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
 if auth.uid() is not null and not public.is_exec() then
  if new.role is distinct from old.role or new.team is distinct from old.team or new.access_code is distinct from old.access_code or new.auth_email is distinct from old.auth_email then
   raise exception 'Role, team and access code can only be changed by executive administrators';
  end if;
 end if;
 return new;
end;
$$;
drop trigger if exists protect_profile_privileges_trigger on public.profiles;
create trigger protect_profile_privileges_trigger before update on public.profiles for each row execute function public.protect_profile_privileges();

create or replace function public.protect_member_task_updates()
returns trigger language plpgsql security definer set search_path=public
as $$
declare actor_role public.app_role;
begin
 select role into actor_role from public.profiles where id=auth.uid();
 if actor_role='member' then
  if old.assignee_id is distinct from auth.uid()
    or new.title is distinct from old.title
    or new.description is distinct from old.description
    or new.team is distinct from old.team
    or new.assignee_id is distinct from old.assignee_id
    or new.created_by is distinct from old.created_by
    or new.due_date is distinct from old.due_date then
   raise exception 'Members may only update the status of tasks assigned to them';
  end if;
 end if;
 return new;
end;
$$;
drop trigger if exists protect_member_task_updates_trigger on public.tasks;
create trigger protect_member_task_updates_trigger before update on public.tasks for each row execute function public.protect_member_task_updates();

create table public.member_invites(
 id uuid primary key default gen_random_uuid(),
 full_name text not null,
 access_code text not null unique,
 auth_email text not null unique,
 role public.app_role not null,
 team public.team_name,
 major text,
 position text,
 token_hash text not null,
 expires_at timestamptz not null,
 used_at timestamptz,
 created_by uuid not null references public.profiles(id),
 created_at timestamptz not null default now(),
 constraint invite_role_team check((role in ('chairman','vice_chairman') and team is null) or (role='leader' and team in ('Research','Technical','Media','Relations','Logistics')) or (role='member' and team in ('Research','Technical','Media','Relations')))
);
alter table public.member_invites enable row level security;
create policy "executives manage invitations" on public.member_invites for all to authenticated using(public.is_exec()) with check(public.is_exec());
grant select,insert,update,delete on public.member_invites to authenticated;
