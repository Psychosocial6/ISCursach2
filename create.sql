-- Чистая БД: create.sql, constraints_and_triggers.sql, func.sql, create_index.sql.
-- Таблицы, типы, внешние ключи и начальные дисциплины.

CREATE TYPE enum_participation_type AS ENUM (
  'SOLO',
  'TEAM'
);

CREATE TYPE enum_format AS ENUM (
  'SINGLE_ELIMINATION',
  'DOUBLE_ELIMINATION',
  'ROUND_ROBIN',
  'SWISS'
);

CREATE TYPE enum_status_tournaments AS ENUM (
  'DRAFT',
  'REGISTRATION',
  'ONGOING',
  'FINISHED',
  'CANCELLED'
);

CREATE TYPE enum_status_applications AS ENUM (
  'PENDING',
  'APPROVED',
  'REJECTED'
);

CREATE TYPE enum_status_match AS ENUM (
  'SCHEDULED',
  'LIVE',
  'FINISHED',
  'CANCELLED'
);

CREATE TYPE enum_status_game AS ENUM (
  'PENDING',
  'LIVE',
  'FINISHED'
);

CREATE TYPE enum_event_type AS ENUM (
  'TECH_LOSS',
  'CANCEL',
  'DISQUALIFICATION'
);

CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  username VARCHAR(255) NOT NULL UNIQUE,
  email VARCHAR(255) UNIQUE,
  password VARCHAR(255),
  name VARCHAR(255),
  surname VARCHAR(255),
  vk_id VARCHAR(255) UNIQUE,
  avatar_url VARCHAR(255),
  role VARCHAR(16) NOT NULL DEFAULT 'USER',
  email_verification_required BOOLEAN NOT NULL DEFAULT FALSE,
  email_verified_at TIMESTAMP WITH TIME ZONE,
  CONSTRAINT chk_users_role CHECK (role IN ('ADMIN', 'USER')),
  CONSTRAINT chk_users_password_email CHECK (password IS NULL OR email IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS avatar_objects (
  object_key VARCHAR(64) PRIMARY KEY,
  owner_id INTEGER REFERENCES users (id) ON DELETE SET NULL,
  status VARCHAR(16) NOT NULL CHECK (status IN ('PENDING_UPLOAD', 'ACTIVE', 'DELETE_PENDING')),
  next_attempt_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
  lease_until TIMESTAMP WITH TIME ZONE,
  lease_token UUID,
  attempts INTEGER NOT NULL DEFAULT 0
);

ALTER TABLE users ADD COLUMN avatar_object_key VARCHAR(64) REFERENCES avatar_objects (object_key);

CREATE TABLE IF NOT EXISTS email_verification_tokens (
    user_id INTEGER PRIMARY KEY,
    token_hash VARCHAR(64) NOT NULL UNIQUE,
    issued_at TIMESTAMP WITH TIME ZONE NOT NULL,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_email_verification_user FOREIGN KEY (user_id) REFERENCES users (id)
        ON UPDATE CASCADE ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS password_reset_tokens (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL,
  token VARCHAR(255) NOT NULL,
  expires_at TIMESTAMP NOT NULL,
  issued_at TIMESTAMP
);

CREATE TABLE IF NOT EXISTS sports (
  id SERIAL PRIMARY KEY,
  name VARCHAR(255) NOT NULL UNIQUE,
  is_cybersport BOOLEAN NOT NULL,
  supports_faceit BOOLEAN NOT NULL
);

CREATE TABLE IF NOT EXISTS teams (
  id SERIAL PRIMARY KEY,
  captain_id INTEGER NOT NULL,
  name VARCHAR(255) NOT NULL UNIQUE,
  tag VARCHAR(10) UNIQUE,
  creation_date TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS tournaments (
  id SERIAL PRIMARY KEY,
  admin_id INTEGER NOT NULL,
  sport_id INTEGER NOT NULL,
  title VARCHAR(255),
  regulations TEXT,
  participation_type enum_participation_type NOT NULL,
  format enum_format NOT NULL,
  status enum_status_tournaments NOT NULL,
  reg_start_date TIMESTAMP NOT NULL,
  reg_end_date TIMESTAMP NOT NULL,
  start_date TIMESTAMP NOT NULL,
  end_date TIMESTAMP NOT NULL,
  max_participants INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS tournament_applications (
  id SERIAL PRIMARY KEY,
  tournament_id INTEGER NOT NULL,
  user_id INTEGER,
  team_id INTEGER,
  status enum_status_applications NOT NULL,
  creation_date TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS matches (
  id SERIAL PRIMARY KEY,
  tournament_id INTEGER NOT NULL,
  participant1 INTEGER,
  participant2 INTEGER,
  winner_id INTEGER,
  bracket_stage VARCHAR(255),
  round_number INTEGER,
  score1 INTEGER,
  score2 INTEGER,
  status enum_status_match NOT NULL,
  winner_next_match_id INTEGER,
  loser_next_match_id INTEGER,
  start_date TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS match_games (
  id SERIAL PRIMARY KEY,
  match_id INTEGER NOT NULL,
  game_number INTEGER NOT NULL,
  score1 INTEGER NOT NULL,
  score2 INTEGER NOT NULL,
  winner_id INTEGER,
  status enum_status_game NOT NULL,
  faceit_id VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS match_protocols (
  id SERIAL PRIMARY KEY,
  match_id INTEGER NOT NULL,
  event_type enum_event_type NOT NULL,
  description TEXT,
  created_by INTEGER NOT NULL,
  creation_date TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS tournament_results (
  id SERIAL PRIMARY KEY,
  tournament_id INTEGER NOT NULL,
  participant_id INTEGER,
  place INTEGER
);

CREATE TABLE IF NOT EXISTS referees (
  id SERIAL PRIMARY KEY,
  tournament_id INTEGER NOT NULL,
  user_id INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS team_members (
  id SERIAL PRIMARY KEY,
  team_id INTEGER NOT NULL,
  user_id INTEGER NOT NULL
);

ALTER TABLE password_reset_tokens
ADD CONSTRAINT fk_prt_user FOREIGN KEY (user_id) REFERENCES users (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE teams
ADD CONSTRAINT fk_teams_captain FOREIGN KEY (captain_id) REFERENCES users (id)
ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE tournaments
ADD CONSTRAINT fk_tournaments_admin FOREIGN KEY (admin_id) REFERENCES users (id)
ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE tournaments
ADD CONSTRAINT fk_tournaments_sport FOREIGN KEY (sport_id) REFERENCES sports (id)
ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE referees
ADD CONSTRAINT fk_referees_tournament FOREIGN KEY (tournament_id) REFERENCES tournaments (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE referees
ADD CONSTRAINT fk_referees_user FOREIGN KEY (user_id) REFERENCES users (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE tournament_applications
ADD CONSTRAINT fk_ta_tournament FOREIGN KEY (tournament_id) REFERENCES tournaments (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE tournament_applications
ADD CONSTRAINT fk_ta_team FOREIGN KEY (team_id) REFERENCES teams (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE tournament_applications
ADD CONSTRAINT fk_ta_user FOREIGN KEY (user_id) REFERENCES users (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE matches
ADD CONSTRAINT fk_matches_tournament FOREIGN KEY (tournament_id) REFERENCES tournaments (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE matches
ADD CONSTRAINT fk_matches_participant1 FOREIGN KEY (participant1) REFERENCES tournament_applications (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE matches
ADD CONSTRAINT fk_matches_participant2 FOREIGN KEY (participant2) REFERENCES tournament_applications (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE matches
ADD CONSTRAINT fk_matches_winner FOREIGN KEY (winner_id) REFERENCES tournament_applications (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE matches
ADD CONSTRAINT fk_matches_winner_next_match FOREIGN KEY (winner_next_match_id) REFERENCES matches (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE matches
ADD CONSTRAINT fk_matches_loser_next_match FOREIGN KEY (loser_next_match_id) REFERENCES matches (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE match_games
ADD CONSTRAINT fk_mg_match FOREIGN KEY (match_id) REFERENCES matches (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE match_games
ADD CONSTRAINT fk_mg_winner FOREIGN KEY (winner_id) REFERENCES tournament_applications (id)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE tournament_results
ADD CONSTRAINT fk_tr_tournament FOREIGN KEY (tournament_id) REFERENCES tournaments (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE tournament_results
ADD CONSTRAINT fk_tr_participant FOREIGN KEY (participant_id) REFERENCES tournament_applications (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE team_members
ADD CONSTRAINT fk_tm_user FOREIGN KEY (user_id) REFERENCES users (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE team_members
ADD CONSTRAINT fk_tm_team FOREIGN KEY (team_id) REFERENCES teams (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE match_protocols
ADD CONSTRAINT fk_mp_match FOREIGN KEY (match_id) REFERENCES matches (id)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE match_protocols
ADD CONSTRAINT fk_mp_created_by FOREIGN KEY (created_by) REFERENCES referees (id)
ON UPDATE CASCADE ON DELETE RESTRICT;

INSERT INTO sports (name, is_cybersport, supports_faceit)
SELECT defaults.name, defaults.is_cybersport, defaults.supports_faceit
FROM (VALUES ('Counter-Strike 2', TRUE, TRUE), ('Dota 2', TRUE, TRUE), ('Шахматы', FALSE, FALSE))
    AS defaults (name, is_cybersport, supports_faceit)
WHERE NOT EXISTS (SELECT 1 FROM sports WHERE sports.name = defaults.name)
ON CONFLICT (name) DO NOTHING;
