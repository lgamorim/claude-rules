# Overlay — Unity Addressables

Add when the project depends on `com.unity.addressables`: a game's
`Packages/manifest.json` lists it, or a Unity package declares it as a
dependency. Compose with `overlays/unity-engine.md`.
`archetype/unity-game.md` still decides whether a game's runtime code
loads an asset through Addressables at all; this module decides how.

The rules outside Testing bind code in every assembly but the test
assemblies and those whose only included platform is Editor. Only the
rules under Testing bind the test assemblies. The rules cover loading
and releasing assets and scenes.

- This module describes Addressables `4.2.0`, the release the Unity
  Manual of the LTS release `overlays/unity-engine.md` names lists as
  released for that editor. No earlier release is supported. A project
  that depends on a newer release keeps to this module. Where that
  release changes an API or behavior this module names, the change that
  meets the difference records it in a path-scoped rule whose `paths:`
  list of globs matches the files the replaced statement governs, in
  the file where `core/workflow-core.md` has a project's own rule go.
  That rule replaces this module's statement only for the difference it
  records.
- Only a component calls a member of `Addressables` or of an
  `AsyncOperationHandle`. A type that is not a component is handed what
  a load produced by the component that made the load.
- Of the methods, properties, and fields of `Addressables`, code uses —
  calls, reads, or assigns — only `LoadAssetAsync`, `LoadAssetsAsync`,
  `LoadSceneAsync`, `Release`, and `UnloadSceneAsync`. It never calls
  `InstantiateAsync`, for the reason the prefab rule below gives.
  Before the first code that uses any other method, property, or
  field, ask the maintainer for a rule for it.

Loading
- A prefab is copied by loading it with `Addressables.LoadAssetAsync`
  and passing the result to `Object.Instantiate`. Each copy is
  destroyed with `Object.Destroy`, and the prefab's handle is released
  after the call that destroys its last copy. The documentation of
  `4.2.0` does not say what `Object.Destroy` does to an instance
  `InstantiateAsync` made, which is why that member is not called.
- An `AssetReference` is held only in a serialized field. Code passes
  its `RuntimeKey` — which the package documents as the key used to
  request the asset at runtime — as the key of an `Addressables` load
  method, and calls no load or release member of the reference.
- `Addressables.LoadSceneAsync` loads in `LoadSceneMode.Additive`,
  given as its `loadMode` argument or in its `LoadSceneParameters`, and
  leaves `activateOnLoad` at its default, `true`. Its default mode,
  `LoadSceneMode.Single`, closes every scene loaded before, and a scene
  that does not activate on load holds up every other Addressables load
  until it is activated.
- While code holds the handle of a scene it loaded through Addressables,
  no scene is loaded in `LoadSceneMode.Single`, through `SceneManager`
  or through Addressables: by default, Addressables releases a scene's
  handle itself when another scene's load in that mode unloads the
  scene.

Releasing
- Code keeps the handle each load returns and releases it once,
  mirroring every load with a release as the package's documentation
  asks. An asset load's handle is released with
  `Addressables.Release(handle)`. A scene load's handle is released by
  `Addressables.UnloadSceneAsync(handle)`: the unload releases it when
  it completes. That call returns a handle of its own, for the unload,
  and is called with `autoReleaseHandle` left at its default, `true`,
  which releases that returned handle when the unload completes. That
  call is the only way the scene is unloaded.
- A load whose handle completes with the status
  `AsyncOperationStatus.Failed` is released all the same, with
  `Addressables.Release(handle)` — a scene load's included, since
  `UnloadSceneAsync` unloads only a scene that was activated. The
  package's documentation calls releasing a failed handle best practice.
- The component that makes a load is the only code that releases its
  handle. It releases the handle when it stops using what the load
  produced, and a handle it still holds in `OnDestroy` is released
  there.
- A component waits for a load with `await handle.Task` inside one of
  its own `async` methods, whose return type is the one
  `overlays/unity-engine.md` gives it — `Awaitable` or `Awaitable<T>`,
  or what an interface or base member the method implements or
  overrides declares — and never through the handle's `Completed`
  event. It never awaits the handle itself and never calls the
  handle's `ToAwaitable`. The documentation of `4.2.0` has both throw
  when the load fails, an exception that holds a second reference to
  release, and has `ToAwaitable` release the handle when the token it
  is given is cancelled. `Task` does neither, which leaves the status
  to read and the one release to the rules above.

Testing
- A test that calls an `Addressables` load method itself keeps each
  handle and releases it in `[TearDown]`, as the rules under Releasing
  say.
