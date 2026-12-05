// A stack's hover card: resting the mouse on a stack's tile shows its whole title, what it
// holds, the days it covers, its description and the first few of its pictures, in place of
// the browser's own tooltip. Asked of the server once per stack (`ask(id, reply)`, the
// component's `timeline:stack_peek`) and kept a little while. Only for a mouse: a touch
// opens the stack, and the card would only be in the way.

const DELAY_MS = 400
const KEEP_MS = 60_000
const GAP = 10

function el(tag, className, text) {
  const node = document.createElement(tag)
  if (className) node.className = className
  if (text) node.textContent = text
  return node
}

function formatDuration(seconds) {
  if (!Number.isFinite(seconds) || seconds <= 0) return ""
  const whole = Math.round(seconds)
  return `${Math.floor(whole / 60)}:${String(whole % 60).padStart(2, "0")}`
}

/** "3 Jan 2026", "3 – 9 Jan 2026", or two whole dates: the days a stack's photos were taken. */
export function formatDays(from, to, locale = document.documentElement.lang || undefined) {
  if (!from) return ""
  const day = (iso) => new Date(`${iso}T12:00:00Z`)
  const options = { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" }
  try {
    const format = new Intl.DateTimeFormat(locale, options)
    if (!to || to === from) return format.format(day(from))
    return format.formatRange ? format.formatRange(day(from), day(to)) : `${format.format(day(from))} – ${format.format(day(to))}`
  } catch (_error) {
    return to && to !== from ? `${from} – ${to}` : from
  }
}

/** The card's insides for `peek` (the server's reply). */
export function buildCard(peek, fallbackTitle = "") {
  const card = el("div", "pkt-peek")
  card.setAttribute("role", "tooltip")
  const title = peek.title || fallbackTitle
  if (title) card.appendChild(el("p", "pkt-peek-title", title))

  const facts = [peek.label, formatDays(peek.from, peek.to)].filter(Boolean).join(" · ")
  if (facts) card.appendChild(el("p", "pkt-peek-facts", facts))
  if (peek.description) card.appendChild(el("p", "pkt-peek-text", peek.description))

  const pages = (peek.pages || []).filter((page) => page.thumb)
  if (pages.length) {
    const grid = el("div", "pkt-peek-pages")
    const more = Math.max(0, (peek.count || 0) - pages.length)
    pages.forEach((page, index) => {
      const cell = el("span", "pkt-peek-page")
      const img = el("img")
      img.src = page.thumb
      img.alt = ""
      img.decoding = "async"
      cell.appendChild(img)
      if (more > 0 && index === pages.length - 1) {
        cell.appendChild(el("span", "pkt-peek-more", `+${more + 1}`))
      } else if (page.kind === "video") {
        cell.appendChild(el("span", "pkt-peek-play", `▶ ${formatDuration(page.duration)}`.trim()))
      }
      grid.appendChild(cell)
    })
    card.appendChild(grid)
  }
  return card
}

/**
 * Where the card goes beside `tile` (both rects in viewport px): to its right, else its left,
 * else under it, else over it; kept inside the window.
 */
export function placeCard(tile, card, viewport) {
  const clampX = (x) => Math.max(GAP, Math.min(x, viewport.width - card.width - GAP))
  const clampY = (y) => Math.max(GAP, Math.min(y, viewport.height - card.height - GAP))
  if (tile.right + GAP + card.width <= viewport.width - GAP) return { left: tile.right + GAP, top: clampY(tile.top) }
  if (tile.left - GAP - card.width >= GAP) return { left: tile.left - GAP - card.width, top: clampY(tile.top) }
  if (tile.bottom + GAP + card.height <= viewport.height - GAP) return { left: clampX(tile.left), top: tile.bottom + GAP }
  return { left: clampX(tile.left), top: clampY(tile.top - GAP - card.height) }
}

export class StackPeek {
  constructor(root, ask) {
    this.root = root
    this.ask = ask
    this.cache = new Map()
    this.tile = null
    this.card = null
    this.timer = null

    this.onOver = (event) => this.over(event)
    this.onOut = (event) => this.out(event)
    this.onHide = () => this.hide()
    root.addEventListener("pointerover", this.onOver)
    root.addEventListener("pointerout", this.onOut)
    root.addEventListener("pointerdown", this.onHide, true)
    root.addEventListener("scroll", this.onHide, { passive: true })
    window.addEventListener("wheel", this.onHide, { passive: true })
    window.addEventListener("keydown", this.onHide)
    window.addEventListener("blur", this.onHide)
  }

  destroy() {
    this.hide()
    this.root.removeEventListener("pointerover", this.onOver)
    this.root.removeEventListener("pointerout", this.onOut)
    this.root.removeEventListener("pointerdown", this.onHide, true)
    this.root.removeEventListener("scroll", this.onHide)
    window.removeEventListener("wheel", this.onHide)
    window.removeEventListener("keydown", this.onHide)
    window.removeEventListener("blur", this.onHide)
  }

  /** What changed in a stack (a title, a photo added): ask again next time. */
  forget() {
    this.cache.clear()
  }

  over(event) {
    if (event.pointerType && event.pointerType !== "mouse") return
    const tile = event.target.closest && event.target.closest(".pkt-tile[data-stack]")
    if (!tile || tile === this.tile || !this.root.contains(tile)) return
    this.hide()
    this.tile = tile
    const id = tile.dataset.stack
    const shownAt = performance.now() + DELAY_MS
    this.fetch(id, (peek) => {
      if (this.tile !== tile || tile.dataset.stack !== id || !peek || peek.error) return
      this.timer = setTimeout(() => this.show(tile, peek), Math.max(0, shownAt - performance.now()))
    })
  }

  out(event) {
    if (!this.tile) return
    const to = event.relatedTarget
    if (to && this.tile.contains(to)) return
    this.hide()
  }

  fetch(id, done) {
    const kept = this.cache.get(id)
    if (kept && performance.now() - kept.at < KEEP_MS) {
      if (kept.peek) done(kept.peek)
      else kept.waiting.push(done)
      return
    }
    const entry = { at: performance.now(), peek: null, waiting: [done] }
    this.cache.set(id, entry)
    this.ask(id, (peek) => {
      entry.peek = peek || { error: true }
      if (entry.peek.error) this.cache.delete(id)
      for (const callback of entry.waiting) callback(entry.peek)
      entry.waiting = []
    })
  }

  show(tile, peek) {
    if (!tile.isConnected) return
    const fallback = tile.querySelector(".pkt-stack-title")?.textContent || ""
    const card = buildCard(peek, fallback)
    card.style.visibility = "hidden"
    document.body.appendChild(card)
    const { left, top } = placeCard(
      tile.getBoundingClientRect(),
      card.getBoundingClientRect(),
      { width: document.documentElement.clientWidth, height: window.innerHeight }
    )
    card.style.left = `${Math.round(left)}px`
    card.style.top = `${Math.round(top)}px`
    card.style.visibility = ""
    this.card = card
  }

  hide() {
    clearTimeout(this.timer)
    this.timer = null
    this.tile = null
    if (this.card) this.card.remove()
    this.card = null
  }
}
