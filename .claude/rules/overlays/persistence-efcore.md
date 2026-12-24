# Overlay — Persistence (EF Core)

Add when the project maps entities with Entity Framework Core.

- An **EF-mapped entity type** is any class a `DbContext` maps, the
  outbox row of `design-event-driven.md` included. The entity of
  `design-domain-model.md` is a narrower thing, so this term keeps its
  qualifier.
- ORM exception to the records rule: EF-mapped entities that require mutable,
  parameterless-constructible state may remain classes with settable
  properties. The exception covers EF-mapped entity types only.
- Keep mapping in the `DbContext` (`OnModelCreating`) or
  `IEntityTypeConfiguration<T>` types — not scattered as data annotations on
  domain types.
- Schema changes go through EF migrations checked into the repo; never
  hand-edit the database.
- Migrations are `dotnet ef migrations add` output, so core's coding
  standards do not bind them. Keep them in one folder that `.editorconfig`
  marks `generated_code = true`, which keeps the analyzers and
  `dotnet format` off them. A migration is edited only to change what it
  does, such as adding a data step, never to satisfy a style rule.
- Anything asserting **provider behavior** — SQL translation, migrations,
  constraints, transactions, concurrency tokens — belongs under
  `.IntegrationTests` against a real engine (Testcontainers/Npgsql). An
  in-memory shim silently diverges from the real provider and gives false
  confidence exactly where it matters.
- The in-memory provider is acceptable only for **mapping/configuration smoke
  tests**: checks on the model's shape (an entity round-trips, a key or index is
  configured) whose result would be identical on any provider. Keep those in the
  unit-test project and don't let them grow into provider assertions.

With `design-domain-model.md`, the rules below bind the code that
overlay binds: under `architecture-areas.md`, the areas whose rows name
it. An entity, a value object, a root, and a domain event are that
overlay's.

- An entity keeps the shape that overlay gives it, which narrows the
  ORM exception above permitting settable properties. Each mapped
  property declares a `private` setter: EF Core does not map a get-only
  property by convention.
- EF Core can create an entity through a constructor whose every
  parameter matches a mapped property by name, as `customerName` matches
  `CustomerName`. A value object mapped by a value converter is such a
  property; one mapped as a complex type is not. An entity with such a
  constructor declares no other for EF Core, unless that constructor
  records a domain event: EF Core would run it for each entity it
  loads, and every loaded root would hold that event again. Such a
  root, and an entity with no constructor EF Core can bind, adds a
  `private` parameterless constructor, which EF Core then uses; it
  assigns `null!` to each non-nullable reference property the compiler
  would otherwise report (`CS8618`), with the comment core requires
  saying that EF Core sets it. No test builds an entity through that
  constructor.
- A value object held in one property is mapped by a value converter
  (`HasConversion`) when it has one member, and as a complex type
  (`ComplexProperty`) when it has several, with an explicit `Property`
  call for each member: without those calls EF Core finds no
  constructor it can bind. An id that is a value object is mapped by
  its value converter like any other, and is the key.
