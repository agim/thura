import { useState, type ReactNode } from 'react'
import { useInfiniteQuery, useQuery } from '@tanstack/react-query'
import { api, type MailItem } from '@lidza/client'
import { ChevronDown, ChevronRight, FilePenLine } from 'lucide-react'
import { ActionButton } from './ActionButton'
import { ActionRow } from './ActionRow'
import { MailReader } from './MailReader'
import { richHTMLText } from './RichTextEditor'
import { displayDate } from '../lib/display-date'
import { downloadContent } from '../lib/download'
import { userError } from '../lib/errors'

type Scope = { workspaceId: string; mailboxId: string }

/** How many earlier messages show above the open one before "Show earlier messages". */
const earlierShown = 2
/** A reply that arrives while the conversation is open appears by itself. */
const refreshEvery = 15000

const senderName = (from: string) => (/^\s*"?([^"<]+?)"?\s*</.exec(from)?.[1] ?? from).trim()
const snippet = (item: MailItem) => (item.textBody || richHTMLText(item.htmlBody)).replace(/\s+/g, ' ').trim().slice(0, 160)

/**
 * The open message (children) inside its conversation, oldest first: the
 * messages before it above, the ones after it below, each one row that
 * expands in place. The rest of the conversation loads beside the message and
 * never holds it back; a failed refresh keeps the rows on screen.
 */
export function MailThread({ scope, item, onOpen, onRead, children }: { scope: Scope; item: MailItem; onOpen: (item: MailItem) => void; onRead: (item: MailItem) => void; children: ReactNode }) {
  const [all, setAll] = useState(false)
  const thread = useInfiniteQuery({ queryKey: ['mail-thread', scope.mailboxId, item.id], initialPageParam: '', queryFn: ({ pageParam, signal }) => api.listMailThread({ ...scope, id: item.id }, { query: { cursor: pageParam }, signal }), getNextPageParam: page => page.nextCursor || undefined, refetchInterval: refreshEvery })
  const others = [...new Map(thread.data?.pages.flatMap(page => page.items).map(message => [message.id, message]) ?? []).values()]
    .filter(message => message.id !== item.id)
    .sort((a, b) => a.createdAt.localeCompare(b.createdAt) || a.id.localeCompare(b.id))
  const isEarlier = (message: MailItem) => message.createdAt < item.createdAt || message.createdAt === item.createdAt && message.id < item.id
  const earlier = others.filter(isEarlier), later = others.filter(message => !isEarlier(message))
  const hidden = all ? 0 : Math.max(0, earlier.length - earlierShown)
  const rows = (messages: MailItem[]) => messages.map(message => <ThreadMessage key={message.id} scope={scope} item={message} onOpen={onOpen} onRead={onRead} />)
  return <>
    {others.length > 0 && <p className="small quiet mail-thread-count">{others.length + 1}{thread.hasNextPage ? '+' : ''} messages in this conversation</p>}
    {thread.isError && !thread.data && <p role="alert">The rest of this conversation could not be loaded: {userError(thread.error)}</p>}
    {(earlier.length > 0 || thread.hasNextPage) && <section className="mail-thread" aria-label="Earlier in this conversation">
      {(hidden > 0 || thread.hasNextPage) && <ActionButton disabled={thread.isFetchingNextPage} onClick={() => { setAll(true); if (thread.hasNextPage) void thread.fetchNextPage() }}>{hidden > 0 && !thread.hasNextPage ? `Show ${hidden} earlier ${hidden === 1 ? 'message' : 'messages'}` : 'Show earlier messages'}</ActionButton>}
      {rows(earlier.slice(hidden))}
    </section>}
    {children}
    {later.length > 0 && <section className="mail-thread mail-thread-later" aria-label="Later in this conversation">{rows(later)}</section>}
  </>
}

function ThreadMessage({ scope, item, onOpen, onRead }: { scope: Scope; item: MailItem; onOpen: (item: MailItem) => void; onRead: (item: MailItem) => void }) {
  const [expanded, setExpanded] = useState(false)
  const draft = item.status === 'draft'
  // A draft is not read here: it opens in its editor.
  const toggle = () => { if (draft) { onOpen(item); return } if (!expanded) onRead(item); setExpanded(!expanded) }
  return <article className="mail-thread-message" data-message={item.id}>
    <button type="button" className={`mail-thread-row ${item.unread ? 'unread' : ''}`} aria-expanded={draft ? undefined : expanded} onClick={toggle}>
      {draft ? <FilePenLine size={16} aria-hidden="true" /> : expanded ? <ChevronDown size={16} aria-hidden="true" /> : <ChevronRight size={16} aria-hidden="true" />}
      <span className="mail-thread-sender">{draft ? 'Draft' : senderName(item.fromAddress)}</span>
      <time dateTime={item.createdAt}>{displayDate(item.createdAt)}</time>
      {!expanded && <span className="mail-thread-snippet">{snippet(item) || '(No text)'}</span>}
    </button>
    {expanded && <ThreadMessageBody scope={scope} item={item} onOpen={onOpen} />}
  </article>
}

function ThreadMessageBody({ scope, item, onOpen }: { scope: Scope; item: MailItem; onOpen: (item: MailItem) => void }) {
  const [error, setError] = useState('')
  const detail = useQuery({ queryKey: ['mail-detail', item.id], queryFn: () => api.getMail({ ...scope, id: item.id }) })
  const held = !!detail.data?.screening && !['clean', 'released', 'not_screened'].includes(detail.data.screening.state)
  async function download(attachmentId: string) { setError(''); try { downloadContent(await api.downloadMailAttachment({ ...scope, id: item.id, attachmentId })) } catch (e) { setError(userError(e)) } }
  return <div className="mail-thread-body">
    <p className="small quiet">From {item.fromAddress} · To {item.toAddress}{item.cc && ` · Cc ${item.cc}`}</p>
    <MailReader {...scope} id={item.id} html={item.htmlBody} text={item.textBody} attachments={detail.data?.attachments ?? []} />
    {(error || detail.error) && <p role="alert">{error || userError(detail.error)}</p>}
    {detail.data?.attachments.map(a => <ActionButton key={a.id} className="attachment" disabled={held} onClick={() => void download(a.id)}>Download {a.name} · {Math.ceil(a.size / 1024)} KB</ActionButton>)}
    <ActionRow label="Conversation message actions"><ActionButton onClick={() => onOpen(item)}>Open this message</ActionButton></ActionRow>
  </div>
}
