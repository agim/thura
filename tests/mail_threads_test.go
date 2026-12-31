package tests

import (
	"bytes"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"testing"
	"time"

	"github.com/agim/lidza/packs/db"
	"thura/schema"
)

// receiveReply delivers a message with its own subject and thread headers
// through the signed relay.
func receiveReply(t *testing.T, n *mailNode, delivery, from, subject, headers string) schema.MailItem {
	t.Helper()
	raw := "From: " + from + "\r\nTo: " + n.box.Address + "\r\nSubject: " + subject + "\r\nMessage-ID: <" + delivery + "@outside.example>\r\n" + headers + "Content-Type: text/plain; charset=utf-8\r\n\r\nBody of " + delivery
	stamp := strconv.FormatInt(n.server.Clock.Now().Unix(), 10)
	mac := hmac.New(sha256.New, []byte(abuseRelaySecret))
	mac.Write([]byte(stamp + "." + delivery + "." + raw))
	request, err := http.NewRequest("POST", n.server.URL+"/api/v1/inbound/"+n.box.ID, bytes.NewBufferString(raw))
	if err != nil {
		t.Fatal(err)
	}
	request.Header.Set("Content-Type", "message/rfc822")
	request.Header.Set("X-Thura-Timestamp", stamp)
	request.Header.Set("X-Thura-Delivery", delivery)
	request.Header.Set("X-Thura-Signature", hex.EncodeToString(mac.Sum(nil)))
	response, err := n.server.Client().Do(request)
	if err != nil {
		t.Fatal(err)
	}
	defer response.Body.Close()
	var item schema.MailItem
	if response.StatusCode != 200 || json.NewDecoder(response.Body).Decode(&item) != nil {
		t.Fatalf("receive %s: %d", delivery, response.StatusCode)
	}
	return item
}

// sentMail is a message this mailbox sent through an API provider, which
// answers its own id and never the Message-ID the recipient sees.
func sentMail(t *testing.T, n *mailNode, thread, to, subject string, age time.Duration) string {
	t.Helper()
	ctx := n.server.Context()
	var id string
	if err := db.From(ctx).QueryRow(ctx, "INSERT INTO mail_item(mailbox_id,author_id,folder,from_address,to_address,subject,text_body,status,provider_id,thread_id,created_at) VALUES($1,$2,'sent',$3,$4,$5,'Our message','sent','provider-uuid',$6,now()-$7::int*interval '1 second') RETURNING id",
		n.box.ID, n.owner.Subject, n.box.Address, to, subject, thread, int(age/time.Second)).Scan(&id); err != nil {
		t.Fatal(err)
	}
	return id
}

func TestRepliesJoinTheConversationTheyAnswer(t *testing.T) {
	n := pushNode(t, "mail-threads.example")
	ctx := n.server.Context()
	sent := sentMail(t, n, "started-here", "Ada <ada@outside.example>", "Offer for the office", time.Hour)

	// The provider's Message-ID is unknown here: the subject and the recipient find the sent message.
	first := receiveReply(t, n, "first", "Ada <ADA@outside.example>", "Re: Offer for the office", "In-Reply-To: <assigned-by-provider@mail.example>\r\nReferences: <assigned-by-provider@mail.example>\r\n")
	if first.ThreadID != "started-here" {
		t.Fatalf("reply to provider mail filed under %q", first.ThreadID)
	}
	// A later reply whose parent is unknown is found by an older reference, under any subject.
	second := receiveReply(t, n, "second", "Bo <bo@outside.example>", "Another subject", "In-Reply-To: <never-seen@mail.example>\r\nReferences: <assigned-by-provider@mail.example> <first@outside.example> <never-seen@mail.example>\r\n")
	if second.ThreadID != "started-here" {
		t.Fatalf("reply found by reference filed under %q", second.ThreadID)
	}
	// Not joined: someone it was never sent to, a new message that only shares
	// the subject, another subject, and mail sent too long ago.
	sentMail(t, n, "long-ago", "ada@outside.example", "Old matter", 100*24*time.Hour)
	unknown := "In-Reply-To: <unknown@mail.example>\r\n"
	for _, c := range []struct{ delivery, from, subject, headers string }{
		{"stranger", "ida@outside.example", "Re: Offer for the office", unknown},
		{"fresh", "ada@outside.example", "Offer for the office", ""},
		{"subject", "ada@outside.example", "Re: Something else", unknown},
		{"old", "ada@outside.example", "Re: Old matter", unknown},
	} {
		if item := receiveReply(t, n, c.delivery, c.from, c.subject, c.headers); item.ThreadID == "started-here" || item.ThreadID == "long-ago" {
			t.Fatalf("%s joined %q", c.delivery, item.ThreadID)
		}
	}

	thread := func(id string) map[string]bool {
		t.Helper()
		var list schema.MailItemList
		n.request(t, "GET", n.base()+"/"+id+"/thread", nil, &list, 200)
		out := map[string]bool{}
		for _, item := range list.Items {
			out[item.ID] = true
		}
		return out
	}
	if got := thread(sent); len(got) != 3 || !got[first.ID] || !got[second.ID] {
		t.Fatalf("conversation of the sent message: %v", got)
	}
	// A message in Trash leaves the conversation of the others, and still opens itself.
	n.request(t, "PATCH", n.base()+"/"+second.ID, map[string]string{"folder": "trash"}, nil, 200)
	if got := thread(sent); len(got) != 2 || got[second.ID] {
		t.Fatalf("conversation with a trashed message: %v", got)
	}
	if got := thread(second.ID); !got[second.ID] {
		t.Fatal("a trashed message lost itself")
	}

	// Reading and starring keep a message's place and date in the list.
	var read schema.MailItem
	n.request(t, "PATCH", n.base()+"/"+first.ID, map[string]bool{"unread": false, "starred": true}, &read, 200)
	if read.Unread || !read.Starred || !read.UpdatedAt.Equal(first.UpdatedAt) {
		t.Fatalf("reading moved the message: %s to %s", first.UpdatedAt, read.UpdatedAt)
	}

	// The migration joins replies stored before this: it moves the reply's
	// whole conversation, and running it again changes nothing.
	pool := db.From(ctx)
	if _, err := pool.Exec(ctx, "UPDATE mail_item SET thread_id='<assigned-by-provider@mail.example>', created_at=now()-CASE WHEN id=$2 THEN interval '2 minutes' ELSE interval '1 minute' END WHERE id=ANY($1::uuid[])", []string{first.ID, second.ID}, first.ID); err != nil {
		t.Fatal(err)
	}
	files, err := filepath.Glob("db/migrations/*_join_mail_replies_to_the_conversation_they_answer.up.sql")
	if err != nil || len(files) != 1 {
		t.Fatalf("migration: %v %v", files, err)
	}
	sql, err := os.ReadFile(files[0])
	if err != nil {
		t.Fatal(err)
	}
	for range 2 {
		if _, err = pool.Exec(ctx, string(sql)); err != nil {
			t.Fatal(err)
		}
		var joined, others int
		if err = pool.QueryRow(ctx, "SELECT count(*) FILTER (WHERE id=ANY($1::uuid[])), count(*) FROM mail_item WHERE thread_id='started-here'", []string{first.ID, second.ID}).Scan(&joined, &others); err != nil || joined != 2 || others != 3 {
			t.Fatalf("migration joined %d of 2, conversation has %d: %v", joined, others, err)
		}
	}
}
