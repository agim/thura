package mailbox

import (
	"context"
	"errors"
	"net/mail"
	"slices"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	queries "thura/db/queries/gen"
)

// threadWindow bounds how old the sent message a reply is matched to by
// subject may be.
const threadWindow = 90 * 24 * time.Hour

// resolveThread is the conversation an arriving message belongs to:
//
//  1. the thread of the newest message it names (In-Reply-To, then References
//     from the newest back) that is in this mailbox;
//  2. the thread its References root names, when the mailbox has one;
//  3. for a reply that names nothing known, the newest message sent from this
//     mailbox to its sender under the same subject. API mail providers assign
//     their own Message-ID, so a reply to mail started here names an id the
//     mailbox never saw;
//  4. otherwise a conversation of its own.
func resolveThread(ctx context.Context, q *queries.Queries, mailboxID string, parsed ParsedMail, now time.Time) (string, error) {
	named := messageIDPattern.FindAllString(parsed.References, -1)
	slices.Reverse(named)
	if parsed.InReplyTo != "" {
		named = append([]string{parsed.InReplyTo}, named...)
	}
	if len(named) == 0 {
		return parsed.Thread, nil
	}
	for i, id := range named {
		if slices.Contains(named[:i], id) {
			continue
		}
		parent, err := q.FindMailThreadParent(ctx, queries.FindMailThreadParentParams{MailboxID: mailboxID, MessageID: id})
		if errors.Is(err, pgx.ErrNoRows) {
			continue
		}
		if err != nil {
			return "", err
		}
		if parent.ThreadID != "" {
			return parent.ThreadID, nil
		}
	}
	known, err := q.MailThreadExists(ctx, queries.MailThreadExistsParams{MailboxID: mailboxID, ThreadID: parsed.Thread})
	if err != nil || known {
		return parsed.Thread, err
	}
	sender, err := mail.ParseAddress(parsed.From)
	if err != nil {
		return parsed.Thread, nil //nolint:nilerr // an unreadable sender only means no match by address
	}
	sent, err := q.ListSentThreadCandidates(ctx, queries.ListSentThreadCandidatesParams{MailboxID: mailboxID, Since: now.Add(-threadWindow), Subject: parsed.Subject})
	if err != nil {
		return "", err
	}
	for _, item := range sent {
		if item.ThreadID != "" && sentTo(item, sender.Address) {
			return item.ThreadID, nil
		}
	}
	return parsed.Thread, nil
}

// sentTo reports whether a message was addressed to address (To, Cc or Bcc).
func sentTo(item queries.MailItem, address string) bool {
	for _, field := range []string{item.ToAddress, item.Cc, item.Bcc} {
		list, err := mail.ParseAddressList(field)
		if err != nil {
			continue
		}
		for _, a := range list {
			if strings.EqualFold(a.Address, address) {
				return true
			}
		}
	}
	return false
}
