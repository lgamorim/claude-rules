# Target frameworks

- `TargetFrameworks` is `net10.0;net11.0`, the .NET releases in support,
  and every test runs on each. `archetype/application.md` asks for no
  matrix; this project adds one.
- Every package keeps one version across both targets, and moves to
  11.x only on the maintainer's instruction. EF Core and its Npgsql
  provider are on 10.x, whose packages run on `net11.0` too.
