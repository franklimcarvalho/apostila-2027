create table users(id uuid primary key, username text unique, pass_hash text, blocked boolean default false);
create table sessions(user_id uuid references users(id), token text primary key, device_id text, last_seen timestamptz default now());
-- login: delete from sessions where user_id=$1; insert into sessions values($1,$2,$3,now());
