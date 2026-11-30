# Archetype — Unity game

For a game built and shipped as a Unity player. Compose with the core rules
except `core/architecture.md`, which this archetype replaces — never import
both — plus `overlays/unity-engine.md`.

Structure (replaces `core/architecture.md`)
- The Unity project is the repository root: `Assets/`, `Packages/`, and
  `ProjectSettings/` sit beside the root `CLAUDE.md`.
- Game code lives under `Assets/<GameName>/Scripts/Runtime/` (assembly
  `<GameName>`) and `Assets/<GameName>/Scripts/Editor/` (assembly
  `<GameName>.Editor`); tests under `Assets/<GameName>/Tests/EditMode/`
  (`<GameName>.EditModeTests`) and `Assets/<GameName>/Tests/PlayMode/`
  (`<GameName>.PlayModeTests`).
- `<GameName>` is the game's one runtime assembly unless the root
  `CLAUDE.md` has a section headed `## Runtime assemblies`. That section
  holds one ordered list of two or more layers, lowest first, each item
  a layer name and, after a dash, what the layer holds. Each layer is
  then a runtime assembly `<GameName>.<Layer>` in
  `Assets/<GameName>/Scripts/<Layer>/`, and there is no `<GameName>`
  assembly and no `Scripts/Runtime/`. No layer is named `Runtime`,
  `Editor`, `EditModeTests`, or `PlayModeTests`.
- Of the game's runtime assemblies, a layer's assembly references only
  those listed before it, so no two reference each other. The rule is
  about the game's own assemblies: which package and third-party
  assemblies a layer references is outside it. `<GameName>.Editor` and
  the test assemblies reference runtime assemblies; no runtime assembly
  references them.
- A new type goes in the layer whose description covers it; a change
  first asks the maintainer when none does or more than one does. The
  list is edited only on the maintainer's instruction: adding,
  removing, renaming, or reordering a layer is an architecture decision,
  never a side effect of a change.
- Third-party content imported into `Assets/` keeps its own top-level folder
  and is never edited in place.
- Every binary file under `Assets/` — textures, audio, models, video, fonts,
  plugin DLLs — is tracked by Git LFS through `.gitattributes`.
- No folder named `Resources` exists under `Assets/<GameName>/`: Unity
  puts every asset in such a folder into the player build, whether or
  not anything uses it, unless the folder sits inside an `Editor`
  folder. The ban covers that case too, so that it has one test. Code
  in a runtime assembly reaches an asset through a serialized field. It
  loads one through Addressables instead only when the task says so and
  `Packages/manifest.json` lists `com.unity.addressables`.
- No `dotnet pack` — the deliverable is the player build.

Conventions
- The game is the boundary, not a consumed API: XML docs are required only
  where intent isn't obvious from the code (core's public-API-docs rule
  relaxes here).
- Components are humble: game rules live in plain C# classes that depend on
  no `UnityEngine.Object` type, so EditMode tests cover them directly; a
  component reads input and Unity state, calls that logic, and applies the
  result.
- Designer-tunable data — stats, balance values, spawn tables — lives in
  ScriptableObject assets, the game's counterpart of `appsettings*.json`.
  Code never writes to a ScriptableObject asset at runtime: in the Editor a
  Play-mode write can be saved into the asset, and a player cannot save it at
  all. Runtime state lives in plain objects.
- A component reaches a component on its own GameObject with `GetComponent`,
  cached in `Awake`. It reaches another GameObject, or a component on one,
  through a serialized field assigned in the Editor or a reference passed by
  whatever creates it — never a method of `GameObject` or
  `UnityEngine.Object` whose name starts with `Find`, never a `GetComponent`
  method whose name ends in `InChildren` or `InParent`, never a `Transform`
  member that yields another `Transform` (`Find`, `GetChild`, `parent`,
  `root`, or enumerating its children), and never a static member: no
  static field, property, or event holds a component, a GameObject, or
  a delegate, directly or in a collection, and a static field whose
  value another type can read or change — directly, or through a
  static property or method of its type — holds only data fixed where
  it is declared: a `const`, or a `static readonly` field nothing
  modifies. A member that breaks either half is a singleton, a
  registry, or an event bus under any name, whether what it shares is
  an object or a `bool`. A private static field that holds data and
  that only its own type's code touches breaks neither: a cached ID,
  or a buffer or a cache that a static method works in, as long as the
  method returns the same result whatever earlier calls left in the
  field. A counter behind a static method that returns the next
  number does not pass that test. The contact rule and the service
  rule below are the only exceptions.
- The other party of a physics contact is known only when the contact
  happens, so no field can hold it. A component resolves it to a
  component with `GetComponentInParent<T>()`, called on the collider the
  contact reports and on nothing else: the `Collider` or `Collider2D`
  parameter of an `OnTrigger…` message, the `collider` of a `Collision`,
  `Collision2D`, `RaycastHit`, `RaycastHit2D`, or
  `ControllerColliderHit`, or a collider a physics query returns or
  writes into a buffer. The call checks the collider's own GameObject
  first and then each parent, so the same call serves a collider on the
  object's root and one on a child of it. Any member of the contact or
  of its collider whose value is the other party's collider, rigidbody,
  articulation body, GameObject, or Transform is used as it is, with no
  lookup. No lookup starts from any of them but the collider — a
  `Collision`'s `transform` is the Rigidbody's when the collider has
  one, not the collider's — and no other lookup the rule above bans is
  used.
- A boot-lifetime service is an object the maintainer has named for
  `GameServices`, the game's one static class for such services. Only
  an object the game creates once, before it loads any scene but its
  first, and keeps until play ends is named for it — audio, saving,
  scene loading. No serialized field reaches such an object from
  another scene, since a scene file cannot save a reference into
  another scene, and no code creates the objects a scene file holds,
  so nothing can pass it to them. An object the maintainer has not
  named is no boot-lifetime service, whatever its lifetime, and is
  reached as the reference rule says. `GameServices` is in
  `<GameName>` or, with layers, in the first layer of the list:
  - It has one static property per service, typed as an interface that
    assembly declares. Reading a property that is not assigned throws
    `InvalidOperationException`.
  - With layers, `GameServices` and those interfaces go in the first
    layer whatever the layers' descriptions say, so that every layer
    can reference them. For these types this rule replaces the
    Structure rule that a new type goes in the layer whose description
    covers it.
  - Its `internal` static `Clear` method unassigns every property.
    `Clear` carries `[RuntimeInitializeOnLoadMethod]` with
    `RuntimeInitializeLoadType.SubsystemRegistration`: when domain
    reload on entering Play mode is disabled, a static keeps its value
    from one Play session to the next, and Unity calls a method so
    marked each time play starts, before any `Awake`.
  - One component assigns the properties, in its `Awake`: the one that
    creates the services. No other code in a runtime assembly assigns
    one, and none calls `Clear`: Unity calls it through the attribute
    and a test through the overlay's `InternalsVisibleTo` rule.
  - Every other component reaches a boot-lifetime service through its
    property, whichever scene it is in and whatever created it: it
    reads the property in `Start` and keeps the value in a field. A
    type that is not a component never reads `GameServices`; the
    component that creates it hands it the service.
  - A service is added to `GameServices`, or removed from it, only on
    the maintainer's instruction. Until the maintainer names a first
    one, the game has no `GameServices`.
  - A test that runs a component reading a property assigns the
    property a fake in `[SetUp]`. A test that assigns a property, or
    runs the component that assigns them, calls `Clear` in
    `[TearDown]`.
- The reference rule and the contact rule bind all code in a runtime
  assembly, whatever its type and
  whichever message runs it: a type that is not a component is
  bound, and so are a component's `Reset` and `OnValidate`. They do not
  bind code in `<GameName>.Editor` — Editor scripts that build or modify
  scenes and prefabs — or in the test assemblies.
- Nothing in a player build is secret: no keys, credentials, or tokens in
  code, assets, or `StreamingAssets/`.

Testing
- Core's red/green/refactor binds code. Four kinds of work have no
  test-first step, because a person judges the result by eye or by
  feel, or because they hold no decision to specify:
  - Asset data — scene layout, art, animation curves, material values,
    ScriptableObject tuning numbers.
  - Presentation code — a type whose members do nothing but show or play
    what they are handed: each takes the values to present as parameters
    and passes them, or a value mapped from them, to Unity objects the
    type holds — a material, a UI element, an animator, a VFX, an audio
    source. Such a type compares nothing except against `null`, calls no
    plain-C# logic, reads no time, and schedules none of its own code to
    run later: no `Invoke`, coroutine, or `await`. It may start an
    effect Unity itself runs over time with a duration it is handed.
    Whatever decides what is presented or when — a threshold, a
    condition, a timing or a delay that code counts — is a game rule in
    a plain C# class, test-first; a component that is not presentation
    code calls it and hands the view the result.
  - Component glue — a member of a component that is not presentation
    code, when the member does only what the "components are humble"
    convention leaves to a component: it reads
    input or Unity state, passes it to plain-C# logic, and applies the
    result. It may hold input or Unity state in a field, unchanged, from
    the callback that receives it to the call that passes it on;
    latching a press or release as the overlay's input rule describes
    counts as holding it unchanged. A member that compares what it reads against
    anything but `null`, computes with it, or times it is not glue; that
    part moves to a plain C# class, test-first.
  - A prototype — a type whose name ends in `Prototype`, written to find
    out how a mechanic plays or feels. The "components are humble"
    convention does not bind it: it may hold game rules in a component,
    untested. One is written only when the task asks for a prototype.
- Of those four, only component glue is owed a test: each glue member
  that applies a result has that result asserted by a PlayMode test that
  runs the component. One test class may cover several members. The
  change that adds or alters such a member writes or updates the test,
  after the member — the change that keeps a prototype included, for
  the glue that remains. Asset data, presentation code, and prototypes
  are owed no test, and the overlay's PlayMode rule does not extend to
  them.
- A prototype becomes a kept feature only on the maintainer's
  instruction. The change that keeps it extracts its game rules into
  plain C# classes, covers them with EditMode tests, and renames what
  remains without the suffix, so no kept feature has a type named
  `…Prototype`.
- CI builds a player for every platform the game ships on, besides running
  the tests: the Editor runs scripts on Mono and managed code stripping
  happens only when a player is built, so IL2CPP and stripping failures
  surface only there.
