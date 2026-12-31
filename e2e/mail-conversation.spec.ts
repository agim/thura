import { createHmac, randomUUID } from 'node:crypto'
import { expect, test, type Page } from '@playwright/test'
import { expectNoSidewaysScroll } from './layout'

// The reader: a message is as tall as its content, so only the page scrolls,
// and the rest of its conversation shows around it, expanding in place.

const workspace = '/api/v1/workspaces/a0000000-0000-4000-8000-000000000001'
const sameOrigin = { 'Content-Type': 'application/json', 'Sec-Fetch-Site': 'same-origin' }
const delivered: string[] = []
let mailbox = { id: '', address: '' }

async function signIn(page: Page) {
  await page.goto('/app/mail')
  await page.getByLabel('Email', { exact: true }).fill('owner-e2e@example.com')
  await page.getByLabel('Password', { exact: true }).fill('thura fixture maple lantern 4829')
  await page.getByRole('button', { name: 'Sign in', exact: true }).click()
  await expect(page.getByRole('button', { name: 'New message', exact: true })).toBeVisible({ timeout: 20000 })
  mailbox = (await (await page.request.get(`${workspace}/mailboxes`)).json()).items[0]
}

async function receive(page: Page, subject: string, id: string, headers: string[], type: string, body: string) {
  const raw = Buffer.from(['From: "Baris Example" <baris@threads.outside.example>', `To: ${mailbox.address}`, `Subject: ${subject}`, `Message-ID: <${id}>`, ...headers, 'MIME-Version: 1.0', `Content-Type: ${type}; charset=utf-8`, '', body].join('\r\n'))
  const stamp = String(Math.floor(Date.now() / 1000)), delivery = `thread-${randomUUID()}`
  const signature = createHmac('sha256', 'synthetic-browser-reader-secret-at-least-32-characters').update(`${stamp}.${delivery}.`).update(raw).digest('hex')
  const response = await page.request.post(`/api/v1/inbound/${mailbox.id}`, { data: raw, headers: { 'Content-Type': 'message/rfc822', 'X-Thura-Timestamp': stamp, 'X-Thura-Delivery': delivery, 'X-Thura-Signature': signature } })
  expect(response.status()).toBe(200)
  const item = (await response.json()) as { id: string }
  delivered.push(item.id)
  return item
}

test.afterEach(async ({ page }) => {
  for (const id of delivered.splice(0)) await page.request.patch(`${workspace}/mailboxes/${mailbox.id}/messages/${id}`, { data: { folder: 'trash' }, headers: sameOrigin })
})

/** How far the message's own document scrolls down inside its frame: nothing, when the frame fits it. */
async function innerScroll(page: Page, scope = page.locator('.reader')) {
  const frame = await (await scope.locator('iframe.safe-email').first().elementHandle())!.contentFrame()
  return frame!.evaluate(() => document.documentElement.scrollHeight - document.documentElement.clientHeight)
}

for (const width of [390, 1440]) {
  test(`a long message fits its content and only the page scrolls at ${width}px`, async ({ page }) => {
    await page.setViewportSize({ width, height: 844 })
    await signIn(page)
    const subject = `Long message ${width} ${Date.now()}`
    const paragraphs = Array.from({ length: 60 }, (_, i) => `<p>Paragraph ${i + 1}: ${'we are expanding our team and are interested in a long-term partnership with your platform, '.repeat(6)}as agreed.</p>`).join('')
    const long = await receive(page, subject, `${randomUUID()}@outside.example`, [], 'text/html', `${paragraphs}<p>The last line</p><script>document.body.dataset.ran = '1'</script>`)
    await page.goto(`/app/mail?message=${long.id}`)
    const frame = page.locator('.reader iframe.safe-email')
    await expect.poll(async () => (await frame.boundingBox())!.height).toBeGreaterThan(1500)
    expect(await innerScroll(page)).toBe(0)
    await expectNoSidewaysScroll(page)
    // Reading the height never lets the message run scripts.
    expect(await frame.getAttribute('sandbox')).toBe('allow-same-origin')
    // The page itself scrolls to the end of the message.
    const last = page.frameLocator('.reader iframe.safe-email').getByText('The last line', { exact: true })
    await last.scrollIntoViewIfNeeded()
    await expect(last).toBeInViewport()
    expect(await page.evaluate(() => scrollY)).toBeGreaterThan(500)
    // A narrower page wraps the text further: the frame follows.
    const before = (await frame.boundingBox())!.height
    await page.setViewportSize({ width: width === 390 ? 300 : 700, height: 844 })
    await expect.poll(async () => (await frame.boundingBox())!.height).toBeGreaterThan(before + 200)
    const content = await frame.evaluate((element: HTMLIFrameElement) => element.contentDocument!.documentElement.getBoundingClientRect().height)
    expect(Math.abs((await frame.boundingBox())!.height - content)).toBeLessThanOrEqual(1)
    expect(await innerScroll(page)).toBe(0)
  })

  test(`a conversation shows around the open message and expands in place at ${width}px`, async ({ page }) => {
    test.setTimeout(90000)
    await page.setViewportSize({ width, height: 844 })
    await signIn(page)
    const tag = `${width}-${Date.now()}`, subject = `Data request ${tag}`, ids = [1, 2, 3, 4, 5].map(n => `${n}-${tag}@outside.example`)
    const items: { id: string }[] = []
    for (let i = 0; i < 4; i++) items.push(await receive(page, i ? `Re: ${subject}` : subject, ids[i], i ? [`In-Reply-To: <${ids[i - 1]}>`, `References: ${ids.slice(0, i).map(id => `<${id}>`).join(' ')}`] : [], 'text/plain', `Message number ${i + 1}`))
    await page.goto(`/app/mail?message=${items[3].id}`)
    const reader = page.getByRole('region', { name: 'Reading pane' })
    await expect(reader.getByText('4 messages in this conversation', { exact: true })).toBeVisible()
    const earlier = page.getByRole('region', { name: 'Earlier in this conversation', exact: true })
    // The two before it, oldest first; the first waits behind a button.
    await expect(earlier.locator('.mail-thread-snippet')).toHaveText(['Message number 2', 'Message number 3'])
    await earlier.getByRole('button', { name: 'Show 1 earlier message', exact: true }).click()
    await expect(earlier.locator('.mail-thread-snippet')).toHaveText(['Message number 1', 'Message number 2', 'Message number 3'])
    await expectNoSidewaysScroll(page)
    if (process.env.THREAD_SHOTS) await page.screenshot({ path: `${process.env.THREAD_SHOTS}/thread-${width}.png` })

    // Expanding reads it in place; the open message and its address stay.
    const first = earlier.locator(`[data-message="${items[0].id}"]`)
    const row = first.locator('.mail-thread-row')
    await expect(row).toHaveClass(/unread/)
    await row.click()
    await expect(first.frameLocator('iframe').getByText('Message number 1', { exact: true })).toBeVisible()
    await expect(row).toHaveAttribute('aria-expanded', 'true')
    await expect(row).not.toHaveClass(/unread/)
    expect(await innerScroll(page, first)).toBe(0)
    await expect(page).toHaveURL(new RegExp(`message=${items[3].id}`))

    // A reply that arrives now appears below, through slow and failed
    // refreshes, and nothing the member expanded closes.
    let failures = 0
    await page.route('**/thread*', route => { failures++; return route.fulfill({ status: 500, json: { error: 'unavailable' } }) })
    const node = await first.elementHandle()
    await receive(page, `Re: ${subject}`, ids[4], [`In-Reply-To: <${ids[3]}>`, `References: ${ids.slice(0, 4).map(id => `<${id}>`).join(' ')}`], 'text/plain', 'Message number 5')
    await expect.poll(() => failures, { timeout: 25000 }).toBeGreaterThan(0)
    await expect(row).toHaveAttribute('aria-expanded', 'true')
    await expect(earlier.locator('.mail-thread-message')).toHaveCount(3)
    await page.unroute('**/thread*')
    const later = page.getByRole('region', { name: 'Later in this conversation', exact: true })
    await expect(later.locator('.mail-thread-snippet')).toHaveText(['Message number 5'], { timeout: 40000 })
    await expect(row).toHaveAttribute('aria-expanded', 'true')
    expect(await first.evaluate((now, old) => now === old, node)).toBe(true)

    // Opening another message of it moves there; Back returns.
    await first.getByRole('button', { name: 'Open this message', exact: true }).click()
    await expect(page).toHaveURL(new RegExp(`message=${items[0].id}`))
    await expect(later.locator('.mail-thread-snippet')).toHaveCount(4)
    await page.goBack()
    await expect(page).toHaveURL(new RegExp(`message=${items[3].id}`))
  })
}
