-- Replies that arrived before conversations were matched by every named message
-- and by the sent message they answer (internal/mailbox/threads.go) started a
-- conversation of their own. Move each such conversation into the one its
-- oldest reply answers: the message it names, else the newest message sent from
-- the mailbox to its sender under the same subject in the 90 days before it.
-- Safe to run again: a joined reply is no longer the oldest of its thread.
-- Repeated because a joined conversation may itself answer a joined one.
DO $$
BEGIN
FOR pass IN 1..10 LOOP
WITH orphan AS (
  SELECT DISTINCT ON (r.mailbox_id, r.thread_id) r.*
  FROM mail_item r
  WHERE r.status='received' AND r.thread_id<>''
  ORDER BY r.mailbox_id, r.thread_id, r.created_at, r.id
), joined AS (
  SELECT o.mailbox_id, o.thread_id AS old_thread, p.thread_id AS new_thread
  FROM orphan o
  CROSS JOIN LATERAL (
    SELECT s.thread_id
    FROM mail_item s
    CROSS JOIN LATERAL (SELECT
      (s.message_id LIKE '<%' AND strpos(o.in_reply_to || ' ' || o.references_header, s.message_id)>0)
      OR (s.provider_id LIKE '<%' AND strpos(o.in_reply_to || ' ' || o.references_header, s.provider_id)>0) AS named) n
    WHERE s.mailbox_id=o.mailbox_id AND s.id<>o.id AND s.thread_id<>'' AND s.thread_id<>o.thread_id AND s.created_at<o.created_at
    AND (n.named OR (
      s.status IN ('sent','captured','delivery_pending','delivery_uncertain')
      AND s.created_at>=o.created_at-interval '90 days'
      AND lower(btrim(regexp_replace(s.subject,'^\s*((re|fwd?|aw|antw|wg|sv|vs|tr|rif|rv)\s*(\[[0-9]+\])?\s*:\s*)+','','i')))<>''
      AND lower(btrim(regexp_replace(s.subject,'^\s*((re|fwd?|aw|antw|wg|sv|vs|tr|rif|rv)\s*(\[[0-9]+\])?\s*:\s*)+','','i')))=lower(btrim(regexp_replace(o.subject,'^\s*((re|fwd?|aw|antw|wg|sv|vs|tr|rif|rv)\s*(\[[0-9]+\])?\s*:\s*)+','','i')))
      AND lower(coalesce(substring(o.from_address from '<([^<>]+)>'),btrim(o.from_address))) IN (
        SELECT lower(coalesce(substring(a from '<([^<>]+)>'),btrim(a)))
        FROM regexp_split_to_table(s.to_address || ',' || s.cc || ',' || s.bcc, ',') a)
    ))
    ORDER BY n.named DESC, s.created_at DESC, s.id DESC LIMIT 1
  ) p
  WHERE (o.in_reply_to<>'' OR o.references_header<>'')
  AND NOT EXISTS (SELECT 1 FROM mail_item e WHERE e.mailbox_id=o.mailbox_id AND e.thread_id=o.thread_id AND e.created_at<o.created_at)
)
UPDATE mail_item i SET thread_id=j.new_thread
FROM joined j WHERE i.mailbox_id=j.mailbox_id AND i.thread_id=j.old_thread;
EXIT WHEN NOT FOUND;
END LOOP;
END $$;
