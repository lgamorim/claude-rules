# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

This is **not an application codebase** — it is a shared, opinionated set of
Claude Code project rules for .NET/C# development. The rules live under
`.claude/rules/` and are meant to be applied when Claude Code writes or reviews
C# code, either directly in this repo or by being referenced/copied into other
.NET repositories.

Reference projects showing these rules applied to real code live under
`examples/` (see "Examples" below). This repository itself ships only
rule files and two scripts — there is no build or test command for the
repository's own content; `tools/check.ps1` is its one lint command.

## Structure

The rules are **composable modules**, not one monolithic set, because projects of
different scope need different subsets — even within the same tech stack:

- **`core/`** (5 files) — every profile imports all of them, except that a
  profile omits `architecture.md` when its archetype states the physical
  layout in its place. `coding-standards.md`, `design-principles.md`,
  `architecture.md`, `testing-philosophy.md`, `workflow-core.md`.
- **`archetype/`** — pick exactly one per project: `library.md`,
  `application.md`, `unity-package.md`, `unity-game.md`.
- **`overlays/`** — orthogonal toggles: `workflow-solo.md` / `workflow-team.md`
  (mutually exclusive; every project needs one),
  `workflow-agent-review-solo.md` / `workflow-agent-review-team.md` (mutually
  exclusive opt-ins matched to the workflow posture), `persistence-efcore.md`,
  `persistence-dapper.md`, `benchmarks.md`, `frontend-mvc.md`,
  `frontend-blazor.md`, `api-aspnetcore.md`, `unity-engine.md`,
  `unity-addressables.md`, `architecture-clean.md`,
  `architecture-vertical-slice.md`, `architecture-areas.md`,
  `architecture-modular-monolith.md`, `architecture-microservices.md`,
  `design-event-driven.md`, `design-domain-model.md`, `design-cqrs.md`,
  `design-event-sourcing.md`.
- **`profiles/`** — thin manifests that `@import` a tailored subset. A consuming
  repo imports **one profile** and gets everything it needs.
- **`templates/`** — skeletons a consuming repo copies and fills in:
  `path-scoped-rule.md` for project-specific rules with YAML `paths:`
  frontmatter, `reviewer-subagent.md` for the reviewer agent behind the
  agent-review overlays. A consuming repo keeps the rule files it owns,
  path-scoped or not, in its `.claude/rules/project/`, a folder
  `tools/sync.ps1` neither writes nor audits.

`tools/sync.ps1` copies a profile and its modules into a target repo, or audits
one for drift with `-Check`. `tools/check.ps1` checks this repository itself:
profile and example imports resolve, no module is dead weight, the lines a
branch adds meet the hygiene rule, the profile tables in `README.md` and
`profiles/README.md` agree, and no `architecture-` or `design-` overlay
holds a library name the script lists or the file name of an overlay
written for a library. It prints `file:line` for each failure and exits
non-zero.
`.github/workflows/check.yml` runs it on every push;
`.github/workflows/example-application.yml` runs the application example's
build, tests, and `dotnet format --verify-no-changes` on a push that
changes a file under `examples/application/` or that workflow file, and
`.github/workflows/example-library.yml` does the same for
`examples/library/` on Linux, Windows, and macOS, adding `dotnet pack`.

## Rules for working on this repository

- **Portable files name no external project.** Everything under `core/`,
  `archetype/`, `overlays/`, `profiles/`, and `templates/` gets copied or
  imported into other repositories, so it must be project-neutral: describe
  *kinds* of projects (library, application, Unity package) and generic tooling
  (BenchmarkDotNet, EF Core, Testcontainers), never a specific repo name. The
  concrete repo→profile mapping belongs only in `README.md`, which never leaves
  this repo.
- **A pattern overlay names no library.** A pattern overlay is an
  overlay whose file name starts with `architecture-` or `design-`. A
  library overlay is any other overlay whose file name does not start
  with `workflow-`. A pattern overlay names no library, framework, or
  package, and no library overlay: neither by its file name, as
  `overlays/persistence-efcore.md`, nor by the prefix of its file
  name, as "the persistence overlays" names two.
  References run one way: a rule that ties a pattern to a library
  lives in the library overlay, which names the pattern overlay,
  places the rule by a term a pattern overlay defines, or says what
  a pattern overlay leaves another imported overlay to say.
  Where that pattern overlay is area-scoped under
  `overlays/architecture-areas.md`, the rule is written to bind only
  the areas that follow it, since no library overlay is area-scoped.
  A pattern overlay leaves room for such a rule by a term it defines,
  as the Clean and Vertical Slice overlays define a persistence
  location, or by referring to another imported overlay without
  naming it. `tools/check.ps1` fails where a pattern overlay holds a
  library overlay's file name or a name on the script's list of
  library names; a change that adds a library overlay extends that
  list so the check fails on each library name in the overlay's
  title, and any other name joins the list on the maintainer's
  instruction. The check knows no other library: the
  review judges the rest. Four kinds of name are not names of a
  library and stay in a pattern overlay:
  - C# language constructs and .NET base-library types.
  - Three the maintainer has ruled baseline: `System.Text.Json`;
    `IServiceCollection`, with the dependency-injection container,
    its scopes, and its lifetimes; and `BackgroundService`, with
    hosted services.
  - The .NET SDK and its build tooling: the name `Microsoft.NET.Sdk`;
    an MSBuild property, item, or metadata whose value names no
    library; `.editorconfig`; and a `dotnet` command the SDK itself
    ships, as `dotnet pack`.
  - The words for the kinds of code a web or UI framework has an
    application write: endpoint, page, page handler, controller,
    controller action, component, middleware, filter, handler.
- **Graduate by file, not by conditional.** Claude treats all imported prose as
  active, so it cannot skip an "if solo…" paragraph in a team project. Anything
  that toggles on a condition the agent cannot observe in its context — team
  size, lifecycle phase — must be its own module, selected by a profile or
  added as an opt-in overlay; that is why `workflow-solo`/`workflow-team`
  are separate files. A condition it can observe — which modules are
  imported, a type's shape — may stay in prose. Only split a module when a
  real profile needs the halves apart.
- **Rule prose two agents would follow differently is a defect**, not a
  style preference: a hedge, an undefined term, or a choice with no stated
  selector is a finding.
- **A claim about how a library, framework, or runtime behaves is verified
  against the release the commit message names**, never taken from memory
  or from the handoff.
- **A claim about Unity is verified against the Unity LTS release
  `overlays/unity-engine.md` names in its first rule — the latest one**,
  never against the editor version of a consuming project. The commit
  message names that LTS by release and editor version, as that rule
  writes them, and, for a claim about a package or an analyzer — the
  Test Framework, Microsoft.Unity.Analyzers — the release of it that was
  checked. When Unity ships a newer LTS, the next change to a Unity
  module — `overlays/unity-engine.md`, `overlays/unity-addressables.md`,
  `archetype/unity-game.md`, `archetype/unity-package.md` — is a
  dedicated branch that re-verifies all four against it and updates the
  release the engine overlay names, and the Addressables release
  `overlays/unity-addressables.md` names to the one the new LTS's Manual
  lists as released for its editor.
- **Don't add speculative profiles.** Profiles map to durable archetypes, not to
  lifecycle phases or every archetype×posture combination. There is deliberately
  no `scaffold`, `library-solo`, or `application-team` profile; posture is one
  orthogonal line a consumer can swap. This is the same YAGNI constraint
  `design-principles.md` imposes on production code.
- **Keep the modules mutually consistent.** A change to naming conventions in
  `core/coding-standards.md` must not contradict examples elsewhere. Every
  module must either be imported by at least one profile or be documented in
  `profiles/README.md` as an opt-in overlay a consumer adds directly (as
  `persistence-efcore.md` is) — otherwise it is dead weight.
- **A convention or correction established for consuming projects is
  recorded in the module it belongs to** — `core/workflow-core.md` or the
  relevant workflow overlay for a workflow one. This repository is the
  rule set's source, so the last two rules of `core/workflow-core.md`,
  written for a repository that consumes the set, do not bind work in
  this repository's own checkout outside `examples/`: there modules
  are edited in place, and a convention that binds only this
  repository's own maintenance — how its rule changes are committed,
  verified, and reviewed — lives in this section, not in a
  `.claude/rules/project/` folder at the repository root. Each project
  under `examples/` consumes the set, and the first of those two rules
  binds work in its folder: a convention or correction established for
  an example is recorded in `examples/<name>/.claude/rules/project/`.
  The second does not: the modules an example imports are this
  checkout's own, edited in place. A copy of this repository checked
  out as a submodule of a repository that consumes the set is not that
  checkout: there both rules bind, and no module is edited.
- **This repo runs `overlays/workflow-agent-review-solo.md` on itself.** Rule
  prose is this repo's production code, so changes get the same two-role flow:
  implement on a `feature/` branch and end with a handoff summary (intent,
  checks done, deliberate deviations); an independent reviewer — a fresh
  context with none of the implementer's state beyond the handoff summary —
  reviews the branch diff against `master` before the merge, judging it
  against the imported modules and the rules in this section, which this
  repo adds to the overlay's rule set, so a finding may cite either. A
  file under `examples/` is judged also against the modules that
  example's own `CLAUDE.md` imports and against that example's own rule
  files: each file in its `.claude/rules/project/` with no `paths:`
  frontmatter, and each one there whose `paths:` globs, taken as
  relative to the example's folder, match the file. The
  maintainer adjudicates the findings, accepted ones land as new commits on
  the branch from an implementer context — one commit per accepted finding,
  in the order the maintainer relays them, so any one can be reverted alone;
  a fix that closes several findings is one commit naming each, placed at
  the first of them in that order — and the squash-merge happens only on
  the maintainer's explicit approval.
- **A review reports a finding only in one of five categories**, each
  citing the rule it violates: a contradiction, naming both locations;
  divergent outputs, naming the two concrete outputs two agents would
  produce — "could be read two ways" alone is not a finding; a false claim
  about a library, framework, runtime, or tool, where a claim naming no
  release or one the reviewer could not check is reported as unverified;
  a breach of any other rule the review judges against; or hygiene. It
  does not re-raise an item the maintainer lists as already adjudicated,
  and it ends with what it verified, in at most five lines.
- **Hygiene:** every line a change's diff adds to a Markdown file is at
  most 80 characters, excluding its line ending, unless it is a table row;
  no line a change's diff adds to any file ends in whitespace; commit
  messages follow `core/workflow-core.md`.
- **The implementer runs `tools/check.ps1` on the committed branch before
  the handoff summary**, and lists the run among the checks done. Every
  failure it prints is fixed or named in the summary as a deliberate
  deviation.
- When changing a rule that consuming repos already copied, expect drift: run
  `tools/sync.ps1 -Check` against those repos rather than assuming they match.

## Examples

`examples/application/` contains a small ASP.NET Core minimal API + EF Core
(Npgsql) sample ("Contoso.Orders") demonstrating the `application-solo` profile
plus the `persistence-efcore` overlay. Its own `CLAUDE.md` imports the profile
via `@../../.claude/rules/profiles/application-solo.md` and adds
project-specific notes; see `examples/application/README.md` for a guided tour of
which file demonstrates which rule.

Build and test it with `dotnet build` / `dotnet test` from that directory,
which need SDK 11 (which carries the .NET and ASP.NET Core 11 runtimes) and
the .NET and ASP.NET Core 10 runtimes; `dotnet test` also needs a running
Docker engine, since the integration tests start Postgres with
Testcontainers.

`examples/library/` contains a small RFC 4180 CSV reader ("Contoso.Csv")
demonstrating the `library-team` profile: a documented public API, the
`net10.0;net11.0` target matrix, `dotnet pack`, and a BenchmarkDotNet
project with a locally recorded baseline. Its `CLAUDE.md` imports
`@../../.claude/rules/profiles/library-team.md`, and its `README.md` is the
guided tour. `dotnet build` / `dotnet test` from that directory need SDK 11
and the .NET 10 and 11 runtimes, and no Docker.

There is no `src/` or `test/` at the repo
root — this repository ships rules only; example/reference code lives under
`examples/`.
