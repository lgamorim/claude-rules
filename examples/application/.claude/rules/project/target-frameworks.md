# Target frameworks

- `TargetFrameworks` is `net10.0;net11.0`, and every test runs on each.
  `archetype/application.md` asks for no matrix; this project adds one.
  A target is added or removed only on the maintainer's instruction,
  whatever becomes of Microsoft's support for either release. When the
  SDK, a package, or a tool reports a target out of support, the change
  asks the maintainer what to do; on its own it never removes the
  target, turns the diagnostic off, or changes a version.
- Every package keeps one version across both targets, and moves to
  11.x only on the maintainer's instruction. EF Core and its Npgsql
  provider are on 10.x, whose packages run on `net11.0` too.
