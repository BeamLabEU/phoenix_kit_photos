// Edit stack's order: the stack's photos as a grid of small pictures, put in order by dragging
// one to its place. A mouse drags at once; a finger holds a photo a moment first, so a swipe
// still scrolls the list. The keys move the photo that has the focus: ←/↑ earlier, →/↓ later,
// Home to the front (the cover), End to the back. The order goes into the form's hidden `order`
// field as uuids joined by commas, and the numbers on the pictures follow; Save sends it.
// The server renders the grid once (`phx-update="ignore"`): what the person arranged survives
// a re-render of the dialog.

const HOLD_MS = 280
const SLOP_PX = 6
const EDGE_PX = 36

/** Which of `rects` (with `index`) the point is over, or -1. */
export function slotAt(rects, x, y) {
  for (const { index, left, right, top, bottom } of rects) {
    if (x >= left && x <= right && y >= top && y <= bottom) return index
  }
  return -1
}

export const PhotoStackOrder = {
  mounted() {
    this.list = this.el.querySelector("[data-order-list]")
    this.input = this.el.querySelector('input[name="order"]')
    if (!this.list || !this.input) return

    this.onDown = (event) => this.down(event)
    this.onMove = (event) => this.move(event)
    this.onUp = (event) => this.up(event)
    this.onKey = (event) => this.key(event)
    this.onTouchMove = (event) => {
      if (this.drag && this.drag.active) event.preventDefault()
    }
    this.onContextMenu = (event) => {
      if (event.target.closest("[data-id]")) event.preventDefault()
    }

    this.list.addEventListener("pointerdown", this.onDown)
    this.list.addEventListener("keydown", this.onKey)
    this.list.addEventListener("touchmove", this.onTouchMove, { passive: false })
    this.list.addEventListener("contextmenu", this.onContextMenu)
  },

  destroyed() {
    this.cancel()
    if (!this.list) return
    this.list.removeEventListener("pointerdown", this.onDown)
    this.list.removeEventListener("keydown", this.onKey)
    this.list.removeEventListener("touchmove", this.onTouchMove)
    this.list.removeEventListener("contextmenu", this.onContextMenu)
  },

  items() {
    return Array.from(this.list.querySelectorAll(":scope > [data-id]"))
  },

  down(event) {
    if (event.button !== 0 || this.drag) return
    const item = event.target.closest("[data-id]")
    if (!item || !this.list.contains(item)) return

    const rect = item.getBoundingClientRect()
    this.drag = {
      item,
      pointerId: event.pointerId,
      touch: event.pointerType !== "mouse",
      active: false,
      x: event.clientX,
      y: event.clientY,
      offsetX: event.clientX - rect.left,
      offsetY: event.clientY - rect.top
    }
    if (!this.drag.touch) event.preventDefault()
    else this.drag.timer = setTimeout(() => this.start(), HOLD_MS)

    window.addEventListener("pointermove", this.onMove)
    window.addEventListener("pointerup", this.onUp)
    window.addEventListener("pointercancel", this.onUp)
  },

  start() {
    const drag = this.drag
    if (!drag || drag.active) return
    drag.active = true
    drag.item.style.zIndex = "2"
    drag.item.style.boxShadow = "0 8px 20px #0006"
    drag.item.style.cursor = "grabbing"
    drag.item.style.transition = "none"
    drag.item.style.scale = "1.06"
    if (navigator.vibrate && drag.touch) navigator.vibrate(10)
    this.follow()
  },

  move(event) {
    const drag = this.drag
    if (!drag || event.pointerId !== drag.pointerId) return
    const far = Math.hypot(event.clientX - drag.x, event.clientY - drag.y) > SLOP_PX
    drag.x = event.clientX
    drag.y = event.clientY

    if (!drag.active) {
      if (!far) return
      // A finger that moves before the hold is a scroll, not a drag.
      if (drag.touch) return this.cancel()
      this.start()
    }
    event.preventDefault()
    this.follow()
  },

  /** The dragged picture under the pointer, and the others making room for it. */
  follow() {
    const drag = this.drag
    const items = this.items()
    const from = items.indexOf(drag.item)
    const rects = items
      .map((item, index) => ({ item, index }))
      .filter(({ item }) => item !== drag.item)
      .map(({ item, index }) => {
        const r = item.getBoundingClientRect()
        return { index, left: r.left, right: r.right, top: r.top, bottom: r.bottom }
      })
    const to = slotAt(rects, drag.x, drag.y)
    if (to >= 0 && to !== from) {
      const target = items[to]
      if (to > from) target.after(drag.item)
      else target.before(drag.item)
      this.changed()
    }

    drag.item.style.translate = ""
    const home = drag.item.getBoundingClientRect()
    const dx = drag.x - drag.offsetX - home.left
    const dy = drag.y - drag.offsetY - home.top
    drag.item.style.translate = `${dx}px ${dy}px`
    this.edgeScroll()
  },

  /** Near the top or bottom of the list while dragging: the list scrolls that way. */
  edgeScroll() {
    cancelAnimationFrame(this.scrollFrame)
    const drag = this.drag
    if (!drag || !drag.active) return
    const box = this.list.getBoundingClientRect()
    const step = drag.y < box.top + EDGE_PX ? -8 : drag.y > box.bottom - EDGE_PX ? 8 : 0
    if (!step) return
    this.scrollFrame = requestAnimationFrame(() => {
      const before = this.list.scrollTop
      this.list.scrollTop += step
      if (this.list.scrollTop !== before && this.drag) this.follow()
    })
  },

  up(event) {
    const drag = this.drag
    if (!drag || event.pointerId !== drag.pointerId) return
    const wasActive = drag.active
    this.cancel()
    if (wasActive) {
      drag.item.focus({ preventScroll: true })
      // The click that ends a drag is not a click.
      const swallow = (click) => {
        click.stopPropagation()
        click.preventDefault()
      }
      window.addEventListener("click", swallow, { capture: true, once: true })
      setTimeout(() => window.removeEventListener("click", swallow, { capture: true }), 0)
    }
  },

  cancel() {
    const drag = this.drag
    this.drag = null
    cancelAnimationFrame(this.scrollFrame)
    window.removeEventListener("pointermove", this.onMove)
    window.removeEventListener("pointerup", this.onUp)
    window.removeEventListener("pointercancel", this.onUp)
    if (!drag) return
    clearTimeout(drag.timer)
    for (const key of ["translate", "scale", "zIndex", "boxShadow", "cursor", "transition"]) drag.item.style[key] = ""
  },

  key(event) {
    const item = event.target.closest("[data-id]")
    if (!item || event.altKey || event.ctrlKey || event.metaKey) return
    const items = this.items()
    const from = items.indexOf(item)
    const last = items.length - 1
    const to = {
      ArrowLeft: from - 1,
      ArrowUp: from - 1,
      ArrowRight: from + 1,
      ArrowDown: from + 1,
      Home: 0,
      End: last
    }[event.key]
    if (to === undefined) return
    event.preventDefault()
    if (to < 0 || to > last || to === from) return
    if (to > from) items[to].after(item)
    else items[to].before(item)
    item.focus()
    item.scrollIntoView({ block: "nearest" })
    this.changed()
  },

  /** The form's `order` and the numbers on the pictures, from the grid as it is now. */
  changed() {
    const items = this.items()
    this.input.value = items.map((item) => item.dataset.id).join(",")
    items.forEach((item, index) => {
      const n = item.querySelector("[data-order-n]")
      if (n) n.textContent = String(index + 1)
    })
  }
}
