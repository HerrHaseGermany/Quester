## Changelog

### 0.7.7

- Learn enemy portraits from observed target/mouseover units and save their model IDs locally, without a bundled NPC database.
- Restore learned portraits after reload, keep generic icons for unknown enemies, and defer bar changes during combat.
- Middle-click an enemy icon to toggle quest priority; right-click to hide a quest until reload or login.
- Offer a quest picker for enemies shared by multiple quests, preserving unrelated quests.
- Open settings from the handle with middle-click to restore hidden quests, and keep combat targeting unchanged.

### 0.7.5

- Defer world map pin updates during combat to avoid protected `SetPassThroughButtons()` calls from MapCanvas.
- Apply the latest pending world map markers after combat while continuing minimap updates during combat.
- Add regression coverage for combat deferral, quest and zone changes, and a single refresh after combat.

### 0.7.4

- Anchor the target window at its top-left handle so resizing and expanding grow right and down.
- Preserve saved window positions and add regression coverage for resizing, dragging, and collapse state.

### 0.7.3

- Remove inheritance from the nonexistent `MapCanvasPinTemplate` to prevent the XML loading warning.
- Initialize map pins with `MapCanvasPinMixin` once Blizzard's map module is available.
- Use MapCanvas mouse callbacks for world map pin tooltips and add regression coverage for deferred loading and pin initialization.

### 0.7.2

- Send tracked map pins and native navigation points to TomTom, updating the arrow as the target changes.
- Support placed user pins when no quest is actively tracked and selected quest offers that have not yet been accepted.
- Recover Quester's hidden TomTom arrow when temporary distance data becomes available again, preserving other selected waypoints.
- Add `/quester tomtom status` with navigation API diagnostics and expand regression coverage.
- Verify the selected quest-offer arrow directly in Retail.

### 0.7.1

- Set the CurseForge package folder to `Quester` through `.pkgmeta`.
- Add a manual upload ZIP builder that preserves the `Quester/` folder and validates TOC versions and files.
- Document the difference between upload packages and GitHub source archives.

### 0.7

- Centralize the addon version in `version.lua` and synchronize all client TOCs.
- Use the shared version in diagnostics.
- Load optional TomTom navigation on Forever/Camelot and the main fallback; check API availability instead of restricting navigation to Retail.

### 0.5.3

- Automatically clear the inventory lock when space is actually freed and resume open quest dialogues.
- Unchanged inventory events and rearranged item stacks do not trigger new attempts.
- Failed retries pause automation again; closed dialogues are not reopened.

### 0.5.2

- Stop automation on inventory or quest log errors and repeated actions without confirmed success.
- Discard pending actions; the error lock persists across dialogue changes.
- Use `/quester resume` to manually resume after resolving the error.

### 0.5.1

- Right-click the handle to collapse or expand target icons; the handle remains visible.
- Save the collapsed state and defer changes during combat until combat ends.

### 0.5.0

- Automatically turn in quests, including selecting completed quests and collecting rewards with at most one choice.
- Accept and turn in quests after the dialogue loads; discard outdated actions when it closes.
- Add `/quester auto on/off` and `/quester turnin`; select trivial quests by default.
- Multiple reward choices and monetary costs require manual input; Shift pauses both functions.

### 0.4.2

- Add a compact target bar with a dark WoW background and a subtle gold border.
- Replace the Unicode character unsupported by the client with a graphical handle.

### 0.4.1

- Fix tooltip errors when hovering over target icons: the text helper returns only the text, without the replacement count.
- Add a regression test that runs the tooltip OnEnter and OnLeave handlers.

### 0.4.0

- Learn NPC names for collection and kill objectives from structured Forever tooltips.
- Match quest IDs and unfinished objective text unambiguously; exclude completed or ambiguous objectives.
- Store mappings by NPC ID, client build and language; prefer actual names over text detection.
- Add regression tests for the reported Rascally Rodents / Stolen Book / Kobold Worker case.

### 0.3.1

- Add `/quester inspect` to display copyable NPC, tooltip, quest log and map diagnostics.
- Mark unavailable modern APIs and provide tooltip and quest log fallbacks for older clients.
- Open the diagnostic window only on explicit command, preserving target detection behavior.

### 0.3.0

- Replace the large quest window with compact, clickable target icons; show details in tooltips.
- Normalize English plurals through specific noun mappings, including Kobold Workers → Kobold Worker.
- Use protected target buttons and defer layout and target changes during combat.
- Make raw troubleshooting data available through `/quester debug`.

### 0.2.0

- Add a movable quest window with original text, enemy names, detection status and a macro preview.
- Add a global target macro and migrate the old character copy after successful creation.
- Extend detection to numbered placeholders, color codes and simple progress counters.
- Keep the window current during combat and while macro updates are disabled.

### 0.1.1

- Prefer C_QuestLog for quest log queries; retain older global APIs as fallbacks.
- Add a regression test for clients without global quest log functions.

### 0.1.0

- Automatically accept quests, with a Shift pause and optional selection of trivial quests.
- Add a character macro for unfinished enemy objectives, updated when quests change.
- Defer changes during combat, handle macro slot limits and save settings.
