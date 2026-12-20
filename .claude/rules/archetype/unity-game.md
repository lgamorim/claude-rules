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
  whatever creates it — never a method that `GameObject` or
  `UnityEngine.Object` itself declares whose name starts with `Find`,
  never a `GetComponent`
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
  number does not pass that test. Where the overlay's analyzer reports
  a private static field that passes that test, in a runtime assembly,
  the member carries `[NoAutoStaticsCleanup]`; in any other assembly
  the overlay alone says which attribute such a field carries. A
  method whose name starts
  with `Find` that a type other than `GameObject` and
  `UnityEngine.Object` declares is not banned by its name. Called on
  an asset the component holds in a serialized field, one that returns
  a part of that asset is allowed unless that part is a GameObject or
  a component; the ban on `Transform` members stands. The contact
  rule and the service rule below are the only exceptions.
- The other party of a physics contact is known only when the contact
  happens, so no field can hold it. A component resolves it to a
  component with `GetComponentInParent<T>()`, called on the collider the
  contact reports and on nothing else: the `Collider` or `Collider2D`
  parameter of an `OnTrigger…` message, the `collider` of a `Collision`,
  `Collision2D`, `RaycastHit`, `RaycastHit2D`, or
  `ControllerColliderHit`, or a collider a physics query returns or
  writes into a buffer. A component that receives the contact may pass
  that collider, as it is, as an argument to another component on its
  own GameObject while it handles the contact:
  `GetComponentInParent<T>()` called there on that parameter is still
  called on the collider the contact reports. The component it is
  passed to keeps it in no field. The call checks the collider's own
  GameObject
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
    marked each time play starts, before any `Awake`. `GameServices`
    resets itself this way, so under the overlay's static-member rule
    the class carries `[NoAutoStaticsCleanup]` and its members carry
    neither attribute.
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
    property a fake in `[SetUp]`: an object the test builds that
    implements the property's interface and reaches none of four
    things: a file, `PlayerPrefs`, a scene load, an audio device.
    Those four are the whole test. The game's own class for the
    service is a fake only when it is a plain C# class and the test
    builds it over stand-ins, declared in a test assembly, for
    whatever would reach one of the four. A test that assigns a
    property, or runs the component that assigns them, calls `Clear`
    in `[TearDown]`.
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
    what they are handed: each takes the values to present as
    parameters, or reads them from a ScriptableObject asset assigned to
    one of the type's serialized fields, and passes them, or a value
    mapped from them, to Unity objects the type holds — a material, a
    UI element, an animator, a VFX, an audio source. Such a type
    compares nothing except against `null`, calls no
    plain-C# logic, reads no time, and schedules none of its own code to
    run later: no `Invoke`, coroutine, or `await`. The rule after this
    list names four things that are no comparison. It may start an
    effect Unity itself runs over time with a duration it is handed.
    It may also run such an effect itself, and is then allowed, for
    each effect it runs, one reading of time and one comparison: it
    keeps what remains of the duration it is handed in a field, and the
    duration too unless it reads it from such an asset,
    reduces what remains in `Update` by that reading, compares it
    against zero to stop, and passes the fraction that remains, or a
    value mapped from it, to those Unity objects. The reading is
    `Time.unscaledDeltaTime` when the task says the effect keeps its
    speed whatever `Time.timeScale` is. It is `Time.deltaTime` when
    the task says the effect follows `Time.timeScale`, or says
    neither and no code in the game's runtime assemblies assigns
    `Time.timeScale`. Where the task says neither and such code
    does, the change asks the maintainer which. Nothing outside the
    type reads those fields or
    a value derived from them, and when the effect ends the type raises
    no event and calls nothing but those Unity objects. A member may
    also test or negate one `bool` it is handed as a parameter, and
    only one in the whole member, which is no comparison under this
    rule; a `bool` the type keeps in a field is not covered. Those two
    allowances aside, whatever decides what is presented or when — a
    threshold, a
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
    part moves to a plain C# class, test-first. The rule after this list
    names four things that are neither a comparison nor a computation.
    A member may test or
    negate one `bool`, and only one in the whole member: that is
    neither a comparison nor a computation under this rule, whether
    the `bool` is Unity state, input the component holds — a latched
    press or release included — or a field the member's own component
    sets, such as a once-only latch or a toggle. The `bool` is one a
    field, a property, or a parameter holds, or one a method that
    takes no argument returns: what a method computes
    from an argument the member passes it, as `CompareTag` and
    `Equals` do, is a comparison of that argument, unless that rule
    names it or what the method returns is a result under the
    sentences below. A member that tests
    two is
    combining them, whether with `&&` or `||` or in separate
    statements, and that condition moves to the plain C# class.
    Comparing two values the member reads or holds with each other is
    a comparison, two `bool` values included. Branching on what the
    plain-C# logic returns is none of these: an `if` on a `bool` it
    returns or a `switch` on an enum it returns applies its result,
    and does not count as the member's one `bool`. What a boot-lifetime
    service returns is such a result. So is what a property holds,
    when it is a property of plain-C# logic, of such a service, or of
    a value either returned. What a member reads through the interface
    of a boot-lifetime service is a result whatever implements the
    service, a component included. What a physics call returns or
    writes is such a result as well, a physics call being a call to a
    method that `Physics`, `Physics2D`, `PhysicsScene`,
    `PhysicsScene2D`, `Collider`, `Collider2D`, `Rigidbody`, or
    `Rigidbody2D` declares, a method named `Equals` aside. It is a
    result throughout the call or read in which a member's own body
    makes the physics call, whether or not a field keeps it as well.
    What any other call or read finds in a field is state, as the
    sentence on fields below says. Two tests of what a physics call
    returned or wrote are no comparison: a `null` test of that value
    or of one reached through it; and a comparison against `0` of
    how many the call found — the number it returned from filling a
    buffer, or the `Length` of a collection it returned — while
    that number or that collection is a result. What either test
    yields is a result too when the value tested, or the one it was
    reached through, is a result. In the call or read in which a
    member's own body makes the physics call, what the test yields
    stays a result whether or not a field keeps it as well. A
    `RaycastHit2D` converted to `bool` is the `null` test of its
    `collider`, wherever the hit is kept.
    Whatever else a member does with what a physics call
    returned or wrote — comparing a distance, computing with a
    point — is judged as it is for any other Unity state the member
    reads. What a method or a property of a component hands on is a
    result too: a value it gets in the call or the read itself —
    from plain-C# logic, from such a service, from a physics call,
    or as a result one of those two tests yields — and returns as
    the same value, or a constant it returns where a `null` check
    kept it from asking. A `bool`, an enum, a struct, or a record that a
    component keeps in a field, an auto-property's included, is state
    that component holds, however it reached the field: neither it
    nor a property of it is a result. The exception, stated above,
    is what a physics call returned or wrote, and what one of the
    two tests yielded from it, in the call or read in which a
    member's own body makes that physics call.
    An object of a plain C# class that is no record, kept in a field
    and asked, is plain-C# logic itself, however it reached the
    field. Results stay
    uncounted however many a member tests or
    negates, in separate statements or joined by `&&` or `||` with
    each other and with the member's one `bool`.
  - A prototype — a type whose name ends in `Prototype`, written to find
    out how a mechanic plays or feels. The "components are humble"
    convention does not bind it: it may hold game rules in a component,
    untested. One is written only when the task asks for a prototype.
- In this rule and in the component-glue rule above, a constant is a
  literal, a `const`, an enum member, or a `static readonly` field
  that nothing modifies. Under the presentation-code and
  component-glue rules above, four things a member does are neither a
  comparison nor a computation, and none counts as the member's one
  `bool`:
  - Packaging — building the value a member of a Unity object takes,
    as a property the code assigns or an argument it passes, in one of
    three forms: a constructor of a struct Unity declares; a copy of
    such a struct with members of the copy assigned; or a static method
    of the struct's type that returns the struct and takes no parameter
    of that type, as `Quaternion.LookRotation` builds a rotation from
    directions. Each argument, and each value assigned to a member of
    the copy, is a constant or a value the member already has, with no
    operator applied to it. `Vector3.Lerp` takes vectors and returns
    one, so it computes.
  - A cache lookup — `TryGetValue` on a cache: a
    `Dictionary<TKey, TValue>` in a private field of the member's own
    type, whose every value that type built for the key it is stored
    under. Code adds an entry only where a lookup misses, replaces and
    removes none, and empties the dictionary only whole. The call
    stands for the `null` check a single cached object gets: where it
    misses, the member builds the value, adds it, and goes on as it
    does where it hits, or treats the miss as it would a `null`. A
    lookup in any other dictionary — one that holds a count, a time,
    or a flag, or one written any other way — is a comparison of its
    key.
  - Walking a list — a `for` statement over a list or an array the
    member holds, and removing an element from a list in a field of
    the member's own type by assigning the last element to that
    element's position and removing the last. The index is a local the
    `for` statement declares. In the statement's header and in the
    removal, the only operands are that index, the number of elements
    — the collection's `Count` or `Length`, or the number a call that
    filled the collection returned — `0`, and `1`. Neither compares or
    computes with an element's value: a loop that tests one, such as a
    remaining time against zero, is judged as any other comparison.
  - Reporting a broken setup — an `if` with no `else`, in `Awake` or
    `Start`, that tests what the Editor assigned against `null` or a
    constant: a serialized field of the component, a value reached
    through one, or a property of its own GameObject. Its body calls
    `Debug.LogError`, and anything else it does is setting the
    component's `enabled` to `false` or returning. The condition's
    result is kept in no local and no field. The `if` may stand in a
    private method that only `Awake` or `Start` calls and that holds
    nothing but such checks, a parameter standing for the value passed
    to it; the method returns `false` where a check failed, and its
    caller tests that result only to set `enabled` to `false` and
    return. A member that compares the same values again, to choose
    what it assigns or uses, is not reporting: that comparison is
    judged as any other. The report itself — the log, the disabling,
    and the return — is no result under the rule below and is owed no
    test; the member owes one for whatever else it applies.
- Of those four, only component glue is owed a test: each glue member
  that applies a result has that result asserted by a PlayMode test that
  runs the component. A member applies no result only when all it
  changes is fields of its own component, as an input callback or an
  `Update` that stores what it reads does; such a member is owed no
  test, and the member that uses those fields is the one asserted.
  Every other glue member applies one: it changes a Unity object,
  calls a boot-lifetime service, calls plain-C# logic that keeps or
  changes state, or raises an event. A member that applies a result
  and branches on a `bool` field its own component sets has each
  branch asserted, the one that applies nothing included. That
  assertion is owed even where what the other branch calls would
  itself ignore a repeat, so that the assertion would pass with the
  field removed: it pins what the component does against a later
  change to either. Input the
  component holds in a field — a latched press or release, a flag set
  while an action is held — is not such a field, so the member that
  reads it owes only the result it applies. One test class may cover
  several members. The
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
