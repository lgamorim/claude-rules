---
paths:
  - "src/Contoso.Orders.Api/**"
---
# Data access rules

- All data access goes through
  `src/Contoso.Orders.Api/Data/OrdersDbContext.cs`: no raw SQL and no
  second `DbContext`.
