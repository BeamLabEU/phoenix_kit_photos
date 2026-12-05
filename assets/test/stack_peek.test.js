import test from "node:test"
import assert from "node:assert/strict"
import { formatDays, placeCard } from "../js/stack_peek.js"

test("the card goes right of the tile, else left, else under, inside the window", () => {
  const viewport = { width: 1000, height: 800 }
  const card = { width: 288, height: 200 }
  assert.deepEqual(placeCard({ left: 100, right: 300, top: 50, bottom: 350 }, card, viewport), { left: 310, top: 50 })
  assert.deepEqual(placeCard({ left: 600, right: 900, top: 700, bottom: 790 }, card, viewport), { left: 302, top: 590 })
  const narrow = { width: 400, height: 800 }
  assert.deepEqual(placeCard({ left: 50, right: 350, top: 100, bottom: 300 }, card, narrow), { left: 50, top: 310 })
})

test("the days of a stack: one day, or a range", () => {
  assert.equal(formatDays(null, null, "en"), "")
  assert.match(formatDays("2026-01-03", "2026-01-03", "en-GB"), /3 Jan 2026/)
  const range = formatDays("2026-01-03", "2026-01-09", "en-GB")
  assert.match(range, /3/)
  assert.match(range, /9 Jan 2026/)
})
