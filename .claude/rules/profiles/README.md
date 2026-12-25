# Profiles — archetype → modules matrix

A profile is a one-line adoption unit: a consuming repo's root `CLAUDE.md`
imports a single profile and gets the tailored subset.

| Profile | core | archetype | workflow | other overlays |
|---|---|---|---|---|
| `library-team` | all 5 | library | team | benchmarks |
| `application-solo` | all 5 | application | solo | — |
| `unity-package` | all 5 | library + unity-package | team | unity-engine, benchmarks |
| `unity-game` | all but architecture | unity-game | solo | unity-engine |

Every profile imports all of `core/`, except that a profile omits
`core/architecture.md` when its archetype states the physical layout in its
place.

Add `overlays/persistence-efcore.md` to any profile whose project uses EF Core,
or `overlays/persistence-dapper.md` when it uses Dapper; a project using both
carries both.

Add `overlays/frontend-mvc.md` when the app serves server-rendered Razor UI
(MVC and/or Razor Pages), or `overlays/frontend-blazor.md` when it renders UI
with Blazor. Both compose with `archetype/application.md`; a hybrid app may
carry both.

Add `overlays/api-aspnetcore.md` when the application serves minimal-API
routes or API controllers with ASP.NET Core and the repo imports
`overlays/architecture-vertical-slice.md` or
`overlays/architecture-microservices.md`. Under the first it has a slice
declare its endpoint and the area expose one method that maps them;
under the second it says which routes are served contracts. Where
neither is imported it binds nothing.

Add `overlays/architecture-clean.md` when the application separates its
Domain, Application, and Infrastructure layers into projects (Clean, Onion,
or Hexagonal architecture; a layered application takes it too). It composes
with `archetype/application.md` and with the persistence and frontend
overlays.

Add `overlays/architecture-vertical-slice.md` instead when each use case is
built as one slice — its handler, request, response, and data access in one
folder of the area's single project. It composes with the same modules, and
for one area it and `architecture-clean.md` are alternatives.

Add `overlays/design-event-driven.md` when parts of the application react to
each other's state changes through events: every event is published through
an outbox and delivered after commit to idempotent consumers. It composes
with `archetype/application.md` and with the architecture and persistence
overlays.

Add `overlays/design-domain-model.md` when the application's business rules
live in a domain model: `sealed record` value objects, entity classes, and
aggregates enforce their own invariants and refuse an operation by throwing
a domain exception. It composes with `archetype/application.md` and with
the architecture, persistence, and event-driven overlays.

Add `overlays/design-cqrs.md` when the application separates the use cases
that change state from those that read it: every use case is a command or a
query with a handler of its own, called directly. It composes with
`archetype/application.md` and with the architecture, persistence, and other
design overlays.

Add `overlays/design-event-sourcing.md` when an aggregate's stored state is
the sequence of domain events its root has recorded: a root is rebuilt by
replaying its stream, and queries read projections written in the
transaction that appends the domain events. An area that follows it also
follows `design-domain-model.md` and `design-cqrs.md`, and `tools/sync.ps1`
refuses to copy or audit a set that holds it without both. It composes with
`archetype/application.md` and with the architecture, persistence, and
event-driven overlays.

Add `overlays/architecture-modular-monolith.md` when the application is
one deployable made of business modules that each own their tables: a
business module reaches another only through its contracts project,
whose contract interfaces only read, and changes another's state only
through an event. An area that follows it also follows
`architecture-clean.md` or `architecture-vertical-slice.md`, and
`tools/sync.ps1` refuses to copy or audit a set that holds it without
either. It composes with `archetype/application.md` and with the
persistence and design overlays.

Add `overlays/architecture-microservices.md` when the application is one
deployable among several, each built and released from a repository of
its own: it shares no code or data store with another, reaches a remote
system through one client type that declares its own wire records,
changes a remote system's state only through an event — one it
publishes through its outbox or one it received — and changes the
routes it serves additively only. It binds the
whole repo, so no row of the area table names it, and a repo whose
application publishes or consumes an event imports
`design-event-driven.md` too. It composes with `archetype/application.md`
and with the other architecture overlays and the persistence, frontend,
and design overlays.

Add `overlays/architecture-areas.md` when an architecture or design overlay
applies to part of the repo and not all of it; a repo that imports both
`architecture-clean.md` and `architecture-vertical-slice.md` always does,
and `tools/sync.ps1` refuses to copy or audit a set that holds both without
it. It has the root `CLAUDE.md` say which area follows which overlay, in a
table like this one:

    ## Architecture areas

    | Area | Paths | Overlays |
    |---|---|---|
    | Ordering | `src/Ordering.*/**`, `test/Ordering.*/**` | `architecture-clean.md` |
    | Catalog | `src/Catalog/**`, `test/Catalog.*/**` | `architecture-vertical-slice.md` |

Add `overlays/unity-addressables.md` when a project with Unity code
depends on `com.unity.addressables`: a game's `Packages/manifest.json`
lists it, or a Unity package declares it as a dependency. It has
components load assets and scenes through `Addressables` and release
every handle they keep, failed ones included. It composes with
`overlays/unity-engine.md` and with either Unity archetype.

Add an agent-review overlay to a project that runs a separate implement agent
and review agent over each change — pick the variant matching the workflow
posture: `overlays/workflow-agent-review-team.md` has the reviewer read the PR
(**team** posture), `overlays/workflow-agent-review-solo.md` has it read the
`feature/` branch diff before the squash-merge (**solo** posture, no PR). Both
are policy only — which model runs each role is pinned in the consuming
repo, not here; `templates/reviewer-subagent.md` in this rule set's source
repository is a skeleton for the `code-reviewer` agent the overlays look for
in the consuming repo's `.claude/agents/` (copy it there and pin the model).

New repo with no code yet? Don't reach for a profile — import the core files
directly until the archetype is clear, then adopt its profile. A fresh repo is a
transient state, not a durable archetype, so it gets no profile of its own.

## Changing workflow posture

The workflow posture baked into each profile (`team` for `library-team` and
`unity-package`, `solo` for `application-solo` and `unity-game`) is a
**default for the common case, not a fixed pairing** — it reflects that
libraries and shared packages tend to be collaborative while single-deployable
apps and games often start solo. Any
archetype works under either posture; there is deliberately no `library-solo`
or `application-team` profile, because posture is one orthogonal line and
enumerating every combination is the fan-out the module system exists to avoid.

To run an archetype under the other posture, don't fork a profile — compose the
one line yourself in your repo's `CLAUDE.md`. For example, a solo library:

    @.../core/coding-standards.md
    @.../core/design-principles.md
    @.../core/architecture.md
    @.../core/testing-philosophy.md
    @.../core/workflow-core.md
    @.../overlays/workflow-solo.md      # solo instead of the team default
    @.../archetype/library.md
    @.../overlays/benchmarks.md

Under Option A (submodule, below), switch postures later by swapping that
single `workflow-solo.md` ⇄ `workflow-team.md` line — plus the matching
agent-review overlay variant, if the set includes one; nothing else changes.

`tools/sync.ps1 -Workflow solo|team` copies exactly that set for you, and prints
the `@import` lines to paste. Because the result no longer matches any profile,
it ships the modules **without** a profile manifest — so import the modules
directly, not a profile.

Under Option B (copy) the import lines select nothing: Claude Code loads
every copied module at launch whether or not `CLAUDE.md` imports it, so
the files on disk are the set, and swapping a line changes nothing.
Switch postures there by syncing again with `-Workflow`. A sync's flags
describe the whole set, so pass `-Add` with every overlay the stamp
records, with the matching agent-review variant in place of the old one
if the set includes one; an overlay left out is not in the new set. The
sync deletes each file the new set does not hold — the old overlays and
any profile manifest — when the target's git tracks it unchanged and
does not mark it skip-worktree or assume-unchanged.
Then point the imports in `CLAUDE.md` at the new set: paste the
`@import` lines the sync prints, or, when it prints none because the new
set is a profile, import that profile.

## Adopting a profile

Option A — submodule (single source of truth, zero drift):
add this repo under `.claude/rules-src/`, then in your root `CLAUDE.md`:

    @.claude/rules-src/.claude/rules/profiles/application-solo.md

At launch only the imported modules load. Once Claude reads files
inside the submodule, Claude Code also loads the submodule's own root
`CLAUDE.md` and every module under its `.claude/rules/`, imported or
not, and a read in one of its examples loads that example's `CLAUDE.md`
and those of its rule files that have no `paths:` frontmatter or match
the file read. Commit a `.claude/settings.json` that keeps the
submodule's `CLAUDE.md` and its examples out:

    {
      "claudeMdExcludes": [
        "**/.claude/rules-src/CLAUDE.md",
        "**/.claude/rules-src/examples/**"
      ]
    }

A pattern for the modules' folders would drop the imported ones too:
Claude Code applies `claudeMdExcludes` to imported files, and both
kinds share folders. A repo that must never load an unimported module
uses Option B.

Option B — copy (self-contained): run `tools/sync.ps1 -Target <repo> -Profile
application-solo` to copy the profile and every module it imports into the
target's `.claude/rules/`, then import the profile from your `CLAUDE.md`.
Claude Code loads the copied modules whether or not `CLAUDE.md` imports
them; the import line names the profile the repo follows.
The sync stamps the source commit and the set's composition — profile, posture,
added overlays — into `.claude/rules/.sync-source`; commit it with the copied
files. Re-run with `-Check` to report drift, files the set no longer contains,
and the commits since the stamped one that touched a file the target carries or
should carry.

Recompose while copying with `-Workflow solo|team` (swap the posture) and
`-Add <overlay>` (append an opt-in overlay, e.g. `persistence-efcore`). The
stamp records the recomposition, so `tools/sync.ps1 -Target <repo> -Check`
audits the stamped set without the flags; flags passed with `-Check` must
describe that set, or it reports the mismatch and stops. A stamp holding only
a commit, or no stamp at all, records no composition: pass `-Check` the
`-Profile`, `-Workflow`, and `-Add` the target was synced with.

## Project-specific rules

A consuming repo's own rules do **not** belong in this shared set: its
own conventions, and narrow, area-specific invariants (a parser's AST
contract, a geometry kernel's epsilon, a Unity package's API floor).
They live in the consuming repo's `.claude/rules/project/` and are
edited there, as `core/workflow-core.md` has an agent do. Claude Code
discovers every `.md` file under `.claude/rules/`, in subfolders too,
so a file there needs no import.

A rule for some of the repo's files is path-scoped: author it from
`templates/path-scoped-rule.md`, which uses YAML `paths:` frontmatter
so the rule loads only when Claude works with a matching file — on
Claude Code before `2.1.288`, only when the Read tool reads one. A
rule for the whole repo has no frontmatter and loads at launch.

A sync writes and audits only the `core/`, `archetype/`, `overlays/`,
and `profiles/` folders of the target's `.claude/rules/`, plus its
`.sync-source` stamp. A rule file the repo adds anywhere else under
`.claude/rules/` — at its top level, or in `project/` — is never
overwritten or deleted, and `-Check` never reports it. A `.md` file
directly inside one of the four folders that the set does not hold is
listed as extra by `-Check`. A sync deletes it when the target's git
tracks it with no staged or unstaged change and does not mark it
skip-worktree or assume-unchanged, and otherwise keeps it and exits
non-zero.
