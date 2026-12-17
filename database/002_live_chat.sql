BEGIN;
CREATE TABLE live_messages (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 room_id uuid NOT NULL REFERENCES live_rooms(id),
 author_id uuid NOT NULL REFERENCES accounts(id),
 body text NOT NULL CHECK (length(body) BETWEEN 1 AND 500),
 created_at timestamptz NOT NULL DEFAULT now(),
 hidden boolean NOT NULL DEFAULT false
);
CREATE INDEX live_messages_room_idx ON live_messages(room_id,id DESC);
COMMIT;
