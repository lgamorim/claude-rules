---
paths:
  - "src/Contoso.Orders.Api/Endpoints/**"
---
# Endpoint rules

- Every handler accepts a `CancellationToken` and threads it through to
  the EF Core calls (`ToListAsync`, `FirstOrDefaultAsync`,
  `SaveChangesAsync`).
- Endpoints are grouped with `MapGroup`.
- A handler that sets the response's status code returns a `Results.*`
  helper instead of a hand-rolled status code.
