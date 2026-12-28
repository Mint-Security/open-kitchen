---
max_turns: 6
allowed_tools: [Read, Glob, Grep, Skill]
---
Can you review this before I merge it? Is anything wrong with it?

```js
function total(items) {
  return items.reduce((sum, item) => sum + item.price * item.quantity)
}
```
