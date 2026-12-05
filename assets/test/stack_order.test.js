import test from "node:test"
import assert from "node:assert/strict"
import { slotAt } from "../js/stack_order.js"

test("the slot under the pointer, or none between them", () => {
  const rects = [
    { index: 0, left: 0, right: 80, top: 0, bottom: 80 },
    { index: 2, left: 172, right: 252, top: 0, bottom: 80 }
  ]
  assert.equal(slotAt(rects, 10, 10), 0)
  assert.equal(slotAt(rects, 200, 40), 2)
  assert.equal(slotAt(rects, 120, 40), -1)
  assert.equal(slotAt([], 1, 1), -1)
})
