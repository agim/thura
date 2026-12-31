-- name: CreateMailbox :one
INSERT INTO mailbox(workspace_id,name,address,config_prefix) VALUES($1,$2,$3,$4) RETURNING *;
-- name: ListMailboxes :many
SELECT * FROM mailbox WHERE workspace_id=$1 ORDER BY name,id;
-- name: GetMailbox :one
SELECT * FROM mailbox WHERE id=$1;
-- name: CreateMailboxAlias :one
INSERT INTO mailbox_alias(mailbox_id,address) VALUES($1,$2) RETURNING *;
-- name: ListPostfixAliases :many
SELECT * FROM mailbox_alias ORDER BY address LIMIT 10001;
-- name: LockMailbox :one
SELECT * FROM mailbox WHERE id=$1 FOR UPDATE;
-- name: FindInboundMail :one
SELECT * FROM mail_item WHERE mailbox_id=$1 AND external_id=$2;
-- name: CreateDraft :one
INSERT INTO mail_item(mailbox_id,author_id,folder,from_address,to_address,cc,bcc,subject,text_body,html_body,thread_id)
VALUES($1,$2,'drafts',$3,$4,$5,$6,$7,$8,$9,$10) RETURNING *;
-- name: ListMailItemsPage :many
SELECT * FROM mail_item
WHERE mailbox_id=sqlc.arg(mailbox_id) AND folder=sqlc.arg(folder)
AND (sqlc.narg(label_id)::uuid IS NULL OR EXISTS (SELECT 1 FROM mail_tag t WHERE t.item_id=mail_item.id AND t.label_id=sqlc.narg(label_id)::uuid))
AND (sqlc.arg(search)::text='' OR strpos(lower(from_address || ' ' || to_address || ' ' || subject || ' ' || text_body), lower(sqlc.arg(search))) > 0)
AND (sqlc.narg(before_time)::timestamptz IS NULL OR (updated_at,id) < (sqlc.narg(before_time)::timestamptz,sqlc.arg(before_id)::uuid))
ORDER BY updated_at DESC,id DESC LIMIT sqlc.arg(page_limit);
-- name: ListLabeledMailPage :many
-- A label view: every message of the mailbox carrying the label, in any
-- folder, newest first. Spam and Trash stay out unless include_spam_trash.
SELECT * FROM mail_item
WHERE mailbox_id=sqlc.arg(mailbox_id)
AND EXISTS (SELECT 1 FROM mail_tag t WHERE t.item_id=mail_item.id AND t.label_id=sqlc.arg(label_id)::uuid)
AND (sqlc.arg(include_spam_trash)::bool OR folder NOT IN ('spam','trash'))
AND (sqlc.arg(search)::text='' OR strpos(lower(from_address || ' ' || to_address || ' ' || subject || ' ' || text_body), lower(sqlc.arg(search))) > 0)
AND (sqlc.narg(before_time)::timestamptz IS NULL OR (updated_at,id) < (sqlc.narg(before_time)::timestamptz,sqlc.arg(before_id)::uuid))
ORDER BY updated_at DESC,id DESC LIMIT sqlc.arg(page_limit);
-- name: GetMailItem :one
SELECT * FROM mail_item WHERE id=$1;
-- name: LockMailItem :one
SELECT * FROM mail_item WHERE id=$1 FOR UPDATE;
-- name: UpdateDraft :one
UPDATE mail_item SET to_address=$2,cc=$3,bcc=$4,subject=$5,text_body=$6,html_body=$7,thread_id=$8,updated_at=now()
WHERE id=$1 AND status='draft' RETURNING *;
-- name: UpdateMailFlags :one
-- Reading or starring a message keeps its place and date in the list; only a
-- move to another folder counts as a change.
UPDATE mail_item SET folder=coalesce(sqlc.narg(folder),folder),starred=coalesce(sqlc.narg(starred),starred),unread=coalesce(sqlc.narg(unread),unread),
updated_at=CASE WHEN coalesce(sqlc.narg(folder),folder)=folder THEN updated_at ELSE now() END
WHERE id=$1 RETURNING *;
-- name: QueueMailItem :one
UPDATE mail_item SET status='queued',send_at=$2,updated_at=now() WHERE id=$1 AND status='draft' RETURNING *;
-- name: CancelMailItem :one
UPDATE mail_item SET status='draft',send_at=NULL,updated_at=now() WHERE id=$1 AND status='queued' RETURNING *;
-- name: SetMailOutcome :exec
UPDATE mail_item SET status=$2,provider_id=$3,folder=$4,delivery_reason=$5,updated_at=now() WHERE id=$1;
-- name: ListMailAttachments :many
SELECT * FROM mail_attachment WHERE item_id=$1 ORDER BY id;
-- name: GetMailAttachment :one
SELECT * FROM mail_attachment WHERE id=$1;
-- name: AddMailAttachment :one
INSERT INTO mail_attachment(item_id,name,content_type,size,object_key,content_id) VALUES($1,$2,$3,$4,$5,$6) RETURNING *;
-- name: InsertInboundMail :one
INSERT INTO mail_item(mailbox_id,author_id,folder,from_address,to_address,cc,subject,text_body,html_body,status,unread,raw_key,external_id,thread_id,message_id,in_reply_to,references_header)
VALUES($1,'','inbox',$2,$3,$4,$5,$6,$7,'received',true,$8,$9,$10,$11,$12,$13)
ON CONFLICT (mailbox_id,external_id) DO UPDATE SET external_id=EXCLUDED.external_id RETURNING *;
-- name: DeleteMailAttachment :execrows
DELETE FROM mail_attachment WHERE id=$1 AND item_id=$2;

-- name: SetMailThreadHeaders :one
UPDATE mail_item SET in_reply_to=$2,references_header=$3,thread_id=$4 WHERE id=$1 RETURNING *;
-- name: ListMailboxIDs :many
SELECT id FROM mailbox ORDER BY id;
-- name: MailObjectReferenced :one
SELECT EXISTS(SELECT 1 FROM mail_attachment a WHERE a.object_key=$1)::boolean AS referenced;
-- name: FindMailThreadParent :one
SELECT * FROM mail_item WHERE mailbox_id=$1 AND (message_id=$2 OR provider_id=$2) ORDER BY created_at DESC,id DESC LIMIT 1;
-- name: ListSentThreadCandidates :many
-- Mail sent from the mailbox under the same subject, reply prefixes aside,
-- newest first: what a reply answers when its In-Reply-To names a
-- Message-ID the provider assigned and never told us.
SELECT * FROM mail_item WHERE mailbox_id=sqlc.arg(mailbox_id) AND status IN ('sent','captured','delivery_pending','delivery_uncertain')
AND created_at>=sqlc.arg(since)::timestamptz
AND lower(btrim(regexp_replace(subject,'^\s*((re|fwd?|aw|antw|wg|sv|vs|tr|rif|rv)\s*(\[[0-9]+\])?\s*:\s*)+','','i')))=lower(btrim(regexp_replace(sqlc.arg(subject)::text,'^\s*((re|fwd?|aw|antw|wg|sv|vs|tr|rif|rv)\s*(\[[0-9]+\])?\s*:\s*)+','','i')))
AND btrim(regexp_replace(subject,'^\s*((re|fwd?|aw|antw|wg|sv|vs|tr|rif|rv)\s*(\[[0-9]+\])?\s*:\s*)+','','i'))<>''
ORDER BY created_at DESC,id DESC LIMIT 20;
-- name: MailThreadExists :one
SELECT EXISTS(SELECT 1 FROM mail_item WHERE mailbox_id=$1 AND thread_id=$2)::boolean AS found;
-- name: ListMailThreadPage :many
-- A conversation: the message itself and the others of its thread, without
-- those in Spam or Trash.
SELECT * FROM mail_item WHERE mailbox_id=sqlc.arg(mailbox_id) AND (id=sqlc.arg(item_id) OR (thread_id<>'' AND thread_id=sqlc.arg(thread_id) AND folder NOT IN ('spam','trash')))
AND (sqlc.narg(before_time)::timestamptz IS NULL OR (updated_at,id)<(sqlc.narg(before_time)::timestamptz,sqlc.arg(before_id)::uuid))
ORDER BY updated_at DESC,id DESC LIMIT sqlc.arg(page_limit);
-- name: ListMailboxLabels :many
SELECT l.* FROM mail_label l LEFT JOIN mailbox b ON b.id=l.mailbox_id
WHERE COALESCE(l.workspace_id,b.workspace_id)=(SELECT mb.workspace_id FROM mailbox mb WHERE mb.id=$1) ORDER BY l.name,l.id;
-- name: GetMailboxLabel :one
SELECT l.* FROM mail_label l LEFT JOIN mailbox b ON b.id=l.mailbox_id WHERE l.id=sqlc.arg(id)
AND COALESCE(l.workspace_id,b.workspace_id)=(SELECT mb.workspace_id FROM mailbox mb WHERE mb.id=sqlc.arg(mailbox_id));
-- name: ListItemLabels :many
SELECT l.* FROM mail_label l JOIN mail_tag t ON t.label_id=l.id WHERE t.item_id=$1 ORDER BY l.name,l.id;
-- name: AddMailTag :exec
INSERT INTO mail_tag(item_id,label_id) VALUES($1,$2) ON CONFLICT(item_id,label_id) DO NOTHING;
-- name: RemoveMailTag :exec
DELETE FROM mail_tag WHERE item_id=$1 AND label_id=$2;
-- name: DeleteLabelTags :exec
DELETE FROM mail_tag WHERE label_id=$1;
-- name: ListVisibleMailboxes :many
SELECT * FROM mailbox WHERE workspace_id=sqlc.arg(workspace_id)
AND (NOT private OR owner_subject=sqlc.arg(subject)) ORDER BY name,id;
-- name: ReservePersonalMailbox :one
INSERT INTO mailbox(workspace_id,name,address,config_prefix,private)
VALUES($1,$2,$3,'',true) RETURNING *;
-- name: AssignPersonalMailbox :execrows
UPDATE mailbox SET owner_subject=sqlc.arg(subject) WHERE id=sqlc.arg(id)
AND workspace_id=sqlc.arg(workspace_id) AND private AND owner_subject IS NULL;

-- name: ClaimInitialMailbox :execrows
UPDATE mailbox SET private=true,owner_subject=sqlc.arg(subject)::text
WHERE workspace_id=sqlc.arg(workspace_id) AND address=sqlc.arg(address)
AND owner_subject IS NULL;

-- name: ReusableInvitationMailbox :one
SELECT b.* FROM mailbox b WHERE b.workspace_id=sqlc.arg(workspace_id) AND b.address=sqlc.arg(address)
AND b.private AND b.owner_subject IS NULL
AND EXISTS(SELECT 1 FROM invitation i WHERE i.mailbox_id=b.id AND i.email=sqlc.arg(email))
AND NOT EXISTS(SELECT 1 FROM invitation i WHERE i.mailbox_id=b.id AND (i.accepted_at IS NOT NULL OR (i.revoked_at IS NULL AND i.expires_at>sqlc.arg(now)::timestamptz)))
FOR UPDATE;

-- name: RevokeReservedMailboxInvitations :exec
UPDATE invitation SET revoked_at=now() WHERE workspace_id=$1 AND mailbox_id=$2 AND accepted_at IS NULL AND revoked_at IS NULL;
-- name: UpdateMailboxSettings :one
UPDATE mailbox SET signature=$2,sender_name=$3 WHERE id=$1 RETURNING *;
-- name: MailboxSenderDefault :one
-- The name outgoing mail carries when the mailbox sets none: the owner's
-- profile name for a private mailbox, the workspace name for a shared one.
SELECT (CASE WHEN m.private THEN COALESCE(u.name,'') ELSE w.name END)::text AS name
FROM mailbox m JOIN workspace w ON w.id=m.workspace_id LEFT JOIN auth_user u ON u.subject=m.owner_subject
WHERE m.id=$1;

-- name: ListMailFilters :many
SELECT * FROM mail_filter WHERE mailbox_id=$1 ORDER BY position,created_at,id;
-- name: ListActiveMailFilters :many
SELECT * FROM mail_filter WHERE mailbox_id=$1 AND enabled ORDER BY position,created_at,id;
-- name: GetMailFilter :one
SELECT * FROM mail_filter WHERE id=$1 AND mailbox_id=$2;
-- name: CountMailFilters :one
SELECT count(*)::int FROM mail_filter WHERE mailbox_id=$1;
-- name: CreateMailFilter :one
INSERT INTO mail_filter(mailbox_id,from_contains,to_contains,subject_contains,has_words,label_id,skip_inbox,mark_read,star,trash,enabled,position)
VALUES(sqlc.arg(mailbox_id),sqlc.arg(from_contains),sqlc.arg(to_contains),sqlc.arg(subject_contains),sqlc.arg(has_words),sqlc.narg(label_id),sqlc.arg(skip_inbox),sqlc.arg(mark_read),sqlc.arg(star),sqlc.arg(trash),sqlc.arg(enabled),
(SELECT coalesce(max(f.position),0)+1 FROM mail_filter f WHERE f.mailbox_id=sqlc.arg(mailbox_id))) RETURNING *;
-- name: UpdateMailFilter :one
UPDATE mail_filter SET from_contains=sqlc.arg(from_contains),to_contains=sqlc.arg(to_contains),subject_contains=sqlc.arg(subject_contains),has_words=sqlc.arg(has_words),
label_id=sqlc.narg(label_id),skip_inbox=sqlc.arg(skip_inbox),mark_read=sqlc.arg(mark_read),star=sqlc.arg(star),trash=sqlc.arg(trash),enabled=sqlc.arg(enabled)
WHERE id=sqlc.arg(id) AND mailbox_id=sqlc.arg(mailbox_id) RETURNING *;
-- name: DeleteMailFilter :execrows
DELETE FROM mail_filter WHERE id=$1 AND mailbox_id=$2;
-- name: FileFilteredMail :one
-- What a filter does to one message: only ever out of the Inbox, never back.
UPDATE mail_item SET folder=sqlc.arg(folder),unread=unread AND NOT sqlc.arg(mark_read)::bool,starred=starred OR sqlc.arg(star)::bool
WHERE id=sqlc.arg(id) AND folder='inbox' RETURNING *;
-- name: ListInboxForFilters :many
-- Received Inbox mail, newest first, for "also apply to mail already in the Inbox".
SELECT * FROM mail_item WHERE mailbox_id=sqlc.arg(mailbox_id) AND folder='inbox' AND status='received'
AND (sqlc.narg(before_time)::timestamptz IS NULL OR (updated_at,id) < (sqlc.narg(before_time)::timestamptz,sqlc.arg(before_id)::uuid))
ORDER BY updated_at DESC,id DESC LIMIT sqlc.arg(page_limit);
