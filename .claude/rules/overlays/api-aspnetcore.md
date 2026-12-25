# Overlay — API (ASP.NET Core)

Add when the application serves ASP.NET Core minimal-API routes, or
actions of a controller none of whose actions returns a view, and the
repo imports `architecture-vertical-slice.md` or
`architecture-microservices.md`. Compose with
`archetype/application.md`.

Each rule below says how ASP.NET Core fills a place one of those two
overlays leaves to an overlay written for a web framework. Where
neither is imported, this overlay binds nothing.

In an area that follows `architecture-vertical-slice.md`, in that
overlay's sense of the word:

- A use case served over a minimal-API route declares its endpoint in
  the slice: `<UseCase>Endpoint` is a `static` class whose one method,
  `Map`, takes an `IEndpointRouteBuilder` and maps the route to the
  handler. `<UseCase>Endpoint` is a fixed name, like the three that
  overlay fixes. A use case served any other way keeps the type that
  serves it in the host, as that overlay says.
- The area's one `public static` class has a second extension method,
  `Map<Name>Endpoints` on `IEndpointRouteBuilder`, when the area's
  slices declare endpoints; `<Name>` is the last segment of `<Area>`.
  It calls each slice's `Map` explicitly, never by scanning the
  assembly. A host calls it and maps nothing of the area itself.
- An area whose slices declare endpoints takes ASP.NET Core through
  `<FrameworkReference Include="Microsoft.AspNetCore.App" />`, never
  through the Web SDK.
- A slice's endpoint is tested through a host, in that host's
  `.IntegrationTests` project.

With `architecture-microservices.md`:

- A served contract of that overlay is a minimal-API route of the
  application, or an action of a controller none of whose actions
  returns a view, together with the types of the bodies it reads and
  writes.
