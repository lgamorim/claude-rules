---
paths:
  - "src/Contoso.Csv/**"
---
# Argument-check rules

- `ReadAsync` checks its arguments before it returns, and only the
  enumeration is deferred, so a bad argument fails at the call, not at
  the first `MoveNextAsync`.
