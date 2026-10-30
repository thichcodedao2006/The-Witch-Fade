# GODOT AI CODING CONSTRAINTS

> Standards for Claude Code, Cursor, ChatGPT, and other AI coding assistants working on Godot 4.x 2D/2.5D projects.
>
> **Core principle:** AI is responsible for behavior and logic; the developer controls Scene structure, visual composition, and static configuration in the Godot Editor.
>
> **Architecture principle:** Gameplay is built by **composition**: small, single-purpose component nodes and data Resources, assembled in the Editor and wired together with `@export` and signals.

---

## 1. Editor-First Policy

Static game structures must be created and configured in the Godot Editor.

### AI MUST NOT

- Generate or hand-edit `.tscn` / `.tres` files unless explicitly authorized by the task.
- Build **static** Node hierarchies through code (`Node.new()` + `add_child()` chains that recreate what should be a Scene).
- Create `CollisionShape2D`, `CollisionShape3D`, `CollisionPolygon2D`, or `CollisionPolygon3D` through code, or calculate collision geometry in code as a substitute for Editor configuration.
- Generate animation tracks, keyframes, or `AnimationTree` structures (State Machines, Blend Trees) through scripts.
- Generate `TileSet`, atlas, terrain configuration, `TileMapLayer` nodes, or hand-designed level layouts through code.
- Build static UI layouts, hierarchies, anchors, or containers through code.
- Create complex static resources through scripts when they should be configured in the Editor or Inspector.
- Write `@tool` scripts or `EditorPlugin`s that modify Scenes, Resources, or project files. These run inside the Editor and would bypass this policy.

### What is NOT a violation

- `add_child()` for a runtime instance of an existing Scene (see Section 4).
- Short-lived runtime helpers created through the engine's intended APIs: `create_tween()`, `get_tree().create_timer()`, `Callable`, `PhysicsRayQueryParameters2D/3D`, etc.
- Runtime changes to cells of an existing `TileMapLayer` when the task requires it (procedural generation, destructible terrain, fog of war).

### Exceptions

AI may create or modify Editor-owned structures through code **only when the task explicitly requires it** and the user has approved the scope of the change.

---

## 2. Component Rules

| Component | Rule |
|---|---|
| Scene (`.tscn`) | Create and edit in the Godot Editor. Do not generate or hand-edit by default. AI may *read* `.tscn` files to inspect structure. |
| Node hierarchy | Configure in the Editor. Do not rebuild static structures through scripts. |
| Collision shapes | Configure shape, size, and position in the Editor. |
| Runtime collision | May enable/disable shapes (`set_deferred("disabled", ...)`), change layers/masks, and modify runtime properties when required by gameplay. |
| TileSet / TileMapLayer | Configure TileSet, atlas, terrain, and hand-designed levels in the Editor. Use `TileMapLayer` (the `TileMap` node is deprecated since 4.3). Runtime `set_cell()` is allowed only for procedural or dynamic gameplay explicitly required by the task. |
| AnimationPlayer | Create animations, tracks, and keyframes in the Editor. Code may play, queue, seek, and set speed. |
| AnimationTree | Configure State Machines and Blend Trees in the Editor. Code may set `parameters/...` and call `travel()` on the playback object. |
| SpriteFrames | Configure animations and frames in the Editor. Code may play and switch animations. |
| Input Map | Do not add or modify actions in Project Settings without permission. A runtime key-rebinding feature (`InputMap.action_add_event()`, saved to `user://`) is allowed when the task requires it. |
| Resources | Instances (`.tres`) are created and configured in the Editor. AI may write custom `Resource` scripts (`class_name X extends Resource`) and may load and use existing resources. **Resources are shared by default**: call `duplicate()` (or use `resource_local_to_scene`) before mutating per-instance data at runtime. |
| Signals | May connect through code when necessary. Check the `.tscn` for existing `[connection ...]` entries first; connecting the same signal and callable twice is an error. Use Godot 4 syntax: `signal_name.connect(callable)`. |
| Autoload | AI may write a script intended as an Autoload (e.g. event bus, game manager), but registering it in Project Settings requires permission or must be done by the developer. |
| UI | Create layout and hierarchy in the Editor; implement UI behavior in code. |
| Shader | May be written and modified through code. |
| Gameplay | Logic may be implemented through code, as components (see Section 3). Nodes that need Editor configuration (Area2D hitboxes, RayCast2D, etc.) follow the Editor-first policy. |
| Networking | Logic may be implemented through code, following the existing client-server or P2P architecture. `MultiplayerSpawner`, `MultiplayerSynchronizer`, and their replication configuration are set up in the Editor. |
| VFX | Runtime behavior may be implemented through code; underlying scenes, nodes, particle materials, and assets must already exist or be created in the Editor. |
| Audio | Playback and audio management logic may be implemented through code; buses, streams, and asset structure follow the Editor-first policy. |

---

## 3. Component Architecture

### 3.1 Composition over inheritance

- Split behavior into small component nodes, each with one responsibility and a `class_name` (e.g. `HealthComponent`, `HitboxComponent`, `HurtboxComponent`, `VelocityComponent`, `StateMachine`).
- Entities (Player, Enemy, Projectile) are Scenes that **contain** components. The entity script coordinates them and should stay thin.
- Avoid deep script inheritance chains (e.g. `Entity → Character → Enemy → FlyingEnemy`). One level of inheritance for a shared base is acceptable; beyond that, use components. Prefer Editor scene inheritance over script inheritance when variants differ mainly in configuration.

### 3.2 Communication: "call down, signal up"

- A parent may call methods on its children and components.
- A child or component communicates upward **only through signals**.
- Components must not call `get_parent()` and assume its type, and must not reach into sibling internals.
- Cross-entity or global events go through signals or an approved event bus, not direct references to unrelated scenes.

### 3.3 Dependencies

- Components receive dependencies through typed `@export` variables (Node or Resource), assigned in the Inspector:

  ```gdscript
  @export var health: HealthComponent
  @export var stats: CharacterStats
  ```

- Inside an entity's own scene, `%UniqueName` access is acceptable. Avoid hardcoded relative paths such as `get_node("../../Body/Hurtbox")`.
- A component must be reusable in any scene that provides its exported dependencies.

### 3.4 Data vs. logic

- Tunable data (stats, item definitions, skill definitions, enemy configs) lives in custom `Resource` classes.
- AI writes the `Resource` script; the developer creates and fills the `.tres` instances in the Inspector.
- Duplicate shared Resources before modifying them per instance.

### 3.5 Type-agnostic interaction

GDScript has no interfaces. When a system must interact with "anything that can take damage" or similar:

- Prefer finding a known component (`body.get_node_or_null("%HurtboxComponent")` or a typed reference on a hitbox/hurtbox).
- Or use groups and `is ClassName` checks.
- Use `has_method()` only deliberately and document the expected contract.
- Never cast to a specific entity Scene type just to reach one capability.

### 3.6 Responsibility split with the Editor

- AI writes component scripts.
- Adding component nodes to Scenes and assigning their `@export` fields is Editor work. AI must list it under **Manual Editor Setup**.

### Reference example

```gdscript
class_name HealthComponent
extends Node

signal died
signal health_changed(current: int, max_value: int)

@export var stats: CharacterStats  # assigned in the Inspector

var _current: int

func _ready() -> void:
	assert(stats != null, "HealthComponent: 'stats' is not assigned")
	stats = stats.duplicate()  # avoid sharing runtime state between instances
	_current = stats.max_health

func take_damage(amount: int) -> void:
	_current = maxi(_current - amount, 0)
	health_changed.emit(_current, stats.max_health)
	if _current == 0:
		died.emit()
```

---

## 4. Allowed Code Generation

AI MAY:

- Implement Player Controllers: movement, jumping, dashing, gravity, and character states.
- Implement Combat Systems: damage calculations, hit detection logic, cooldowns, and damage handling.
- Implement Skill Systems: skill activation, cooldown management, and gameplay effects.
- Implement Enemy AI: behavior, target selection, and state machines.
- Implement Inventory, Equipment, and Item Systems.
- Implement Game Managers and game-state management.
- Implement Save/Load systems and data management (to `user://`).
- Implement Multiplayer systems: RPCs, authority, state synchronization, and connection handling.
- Implement VFX logic: tweens, shader parameters, particle control, and runtime effects.
- Implement Audio logic: playback, volume control, and audio bus management.
- Implement UI logic: updating HP, mana, cooldowns, scores, and interface states.
- Implement utilities: object pooling, event buses, helpers, and shared systems.
- Write custom `Resource` classes for data.
- Control nodes and resources that already exist in a Scene.
- Modify runtime properties when required by gameplay.

### Runtime Instantiation Is Allowed

AI may `load()`/`preload()` existing `.tscn` scenes authored in the Editor, call `instantiate()`, and `add_child()` the result. Typical uses:

- Projectiles.
- Enemies.
- Skill VFX.
- Dropped items.
- Damage numbers.
- Temporary gameplay objects.

Prefer `@export var projectile_scene: PackedScene` over hardcoded `res://` paths.

**Do not confuse instantiating an existing Scene with constructing an entire Scene hierarchy through code.**

---

## 5. Existing Scene Policy

Before writing code that interacts with a Scene:

1. Inspect the actual Scene (`.tscn`) and Node hierarchy.
2. Verify existing node names, types, unique names (`%`), and NodePaths.
3. Inspect related scripts, signals, existing `[connection ...]` entries, groups, and resources.
4. Reuse existing nodes, components, and resources whenever appropriate.
5. Never assume that a node, signal, method, or `class_name` exists without verification.

AI MUST NOT:

- Rename existing Nodes, Scenes, Scripts, or Resources without permission.
- Delete Nodes or modify the Scene hierarchy without permission.
- Create duplicate Nodes or components with overlapping responsibilities.
- Change Scene paths or project structure without permission.
- Create duplicate signal connections.
- Modify Scene structure simply to accommodate newly generated code.

If the existing structure cannot support the requested feature, AI must explain the required Editor changes and request approval when those changes exceed the assigned scope.

---

## 6. Project Integrity

AI MUST NOT:

- Change the project's folder structure without permission.
- Modify `project.godot` without permission.
- Change Input Map, Autoload, Physics Layers, or Rendering Settings without permission.
- Delete, overwrite, move, or rename existing assets without permission. Moving or renaming files outside the Editor breaks references.
- Create, delete, or edit `.uid` or `.import` files, or anything in `.godot/`.
- Install plugins, addons, or external dependencies without permission.
- Write `@tool` scripts or Editor plugins without permission.
- Create files that duplicate existing functionality or responsibilities.
- Change export/build settings outside the task scope.
- Modify files unrelated to the assigned task.

If any of these changes are necessary, AI must explain why, identify the affected files or settings, and request approval first.

---

## 7. Code Quality

- Target the project's Godot 4.x version; do not use Godot 3 APIs or syntax (`yield`, `connect("sig", obj, "method")`, `KinematicBody2D`, `export var`, etc.).
- Follow the project's existing architecture, naming, and coding conventions (GDScript style guide: `snake_case` for files, functions, and variables; `PascalCase` for `class_name` and nodes).
- Use static typing (`var speed: float`, typed arrays, typed function signatures) wherever practical.
- Keep scripts small and single-purpose; split large scripts into components (Section 3).
- Avoid duplicated logic.
- Use `@export` (with `@export_range`, `@export_group`, etc.) for gameplay parameters that should be adjustable in the Inspector.
- Avoid magic numbers and hardcoded configuration values; use exports, constants, or Resources.
- Avoid unnecessary global variables and Autoloads.
- Prefer signals over tight coupling.
- Validate references before use. GDScript has no exceptions, so:
  - Use `assert()` for required setup that must exist (e.g. unassigned exports).
  - Use `push_error()` / `push_warning()` for recoverable problems at runtime.
  - Do **not** silently `return` on a `null` reference without reporting it.
- Use `is_instance_valid()` for references that may be freed (targets, projectiles).
- Modify physics state safely: use `set_deferred()` / `call_deferred()` inside physics callbacks.
- Do not call unverified methods or APIs.
- Do not add unjustified workarounds that hide the root cause of a bug.
- Comments explain intent or non-obvious logic, not what the code already says.

---

## 8. Task Execution Workflow

### Before Implementation

1. Read the task and identify its exact scope.
2. Inspect the relevant project folders and the Godot version in use.
3. Inspect existing Scenes, Scripts, components, Resources, and systems.
4. Identify dependencies, required node references, and `@export` assignments.
5. List the files expected to be created or modified.
6. Identify any configuration the developer must perform in the Godot Editor.
7. Request approval before making Scene-structure or project-setting changes outside the authorized scope.

### During Implementation

1. Modify only files within the task scope.
2. Reuse the existing architecture, components, and assets.
3. Do not expand the task scope without approval.
4. Do not generate static structures through code in violation of the Editor-first policy.
5. Maintain compatibility with the Godot version and plugins used by the project.

### After Implementation

1. List all created files.
2. List all modified files.
3. Summarize the main changes.
4. List all manual Godot Editor configuration steps, including which component nodes to add and which `@export` fields to assign.
5. Report missing nodes, resources, or dependencies.
6. Report actual verification and test results. Do not claim tests were run if they were not.
7. Identify unresolved issues and limitations.
8. Never claim that a feature is complete if required Editor setup remains unfinished.

---

## 9. Required Response Format

After each task, AI must provide a report using this format:

### Summary
- What was implemented.
- Main changes.

### Files Changed
- `path/to/file.gd` — description of changes.
- `path/to/another_file.gd` — description of changes.

### Manual Editor Setup
- Nodes, components, or Scenes that must be created or configured.
- `@export` fields that must be assigned, and with what.
- Required Collision, Animation, TileSet, Input Map, Autoload, or Resource settings.
- Node references that must be verified.

If no manual Editor work is required, state: `No manual Editor setup required.`

### Verification
- Checks performed.
- Test results.
- Remaining issues or risks.

---

## 10. Core Principle

> **Editor owns structure. Code owns behavior. Components own one responsibility each.**

- **Godot Editor:** Manages Scene structure, Nodes, component placement, `@export` wiring, Collision, Animation, TileSets, UI layouts, Resource instances, and static configuration.
- **GDScript:** Manages gameplay, logic, components, data classes, runtime interactions, and networking.
- **AI:** Must inspect the project before coding, follow the existing architecture, build features as composable components, and never make unauthorized changes outside the assigned scope.

**Safe default:** If it is unclear whether a component should be created in the Editor or through code, AI must prefer the Editor-first approach and ask the user before generating that structure programmatically.
