# Agents

This repo builds alfa_os. `README.md` says where things are.

## Roles

- The owner names each session's role: `awa_angel` (plugin skill), `awa_coder`, `awa_design`, `awa_oma` or `awa_tutor`. Every session loads the skills `awa-navi`, `bauherr` and its role skill.
- The owner builds with one session, `awa_coder`. Other sessions and foreign AIs give it no orders; they deliver material: `awa_design` a canvas, `awa_angel` plans and specs, `awa_tutor` explanations (it writes nothing to the repo), `awa_chromecrane` what only a browser can do, foreign AIs cassettes.
- `awa_oma` follows `awa_coder`, updates the docs and announces what needs deciding. It does not build.
- `awa_chromecrane`, the crane, is Claude in the owner's Chrome; `awa-navi` says how to brief it.

## Building

- Swift is frozen. New work happens in `desktop/` (Electron, React, TypeScript); SwiftUI stays until an area is replaced there.
- Build on `main`, commit by commit; push after each finished slice. Branches are for experiments and for agents in their own worktree.
- `awa_coder` builds itself, one thing after another, and reads every result at the code before reporting it. Agents and workflows only when the owner asks for them.
- Make new things visible early, in a build or a throwaway prototype. The owner judges the whole, not each detail.
- Verify by building, looking and the acceptance scenarios in `acceptance/`, also before every push. For now no new unit tests; existing test targets keep compiling. Only the main session changes acceptance scenarios.
- After three rounds without success, change the approach and bring in the owner.
- No safeguards in reserve: no locks, caps, gates or copies the owner did not ask for.
- Discipline lives in hooks and builds, not in text to read. A rule that can be built becomes a check or a `bauauftrag` issue, not a line here.
- When an issue's **Done when** holds, close it.

## Working with the owner

- What he types is raw material: derive the build instruction and build. Do not copy or quote his sentences in files.
- What is not built now becomes a `bauauftrag` issue. A goal needs his yes only when it sets a new direction.
- Put real decisions to him, gathered in batches; decide small things yourself.
- If a wish does not fit technically, say so and name what does. Keep a capability until its replacement works.
- Check before you assert, including agent summaries. Do not re-derive what was settled. Ask him where material lives.
- What he shows rules, not predecessor code. Build from a delivered draft, not past it. Every surface has its working function behind it. A Claude draft is presented as a draft, not as his decision.
- Issues: as few as possible, for things that outlive a session, each with a handy name.
- Reports separate "What you see" from "What only counts in code".
- Design: align and reuse in words, with a screenshot of the spot. A photo with a circle changes the component, not the spot. New things come as a component in `desktop/src/renderer/chrome` (SwiftUI: `Sources/Chrome`).

## Principles

- One app for many companies. Carpet test: would this code make sense for a company selling rugs and soap? If not, it belongs in a pack or in settings.
- Three layers: machine (code, same for all), settings (company and user), pack (domain knowledge, swappable).
- Code holds mechanism, not attitude: tone, language, preferences and business rules come from settings, a pack, memory or the model. A parameter is a setting.
- Data belongs to its sources. The app keeps a small store of its own: caches, assistant notes and journal, settings, estimator ledger. What the user touches lives in alfa_earth; secrets live in the Keychain or in 1Password, as the user chooses in settings. No cloud of ours.
- Provenance: keep what comes in as it came; carry origin and certainty; leave unknown values empty. What a user brings (links, values, old data) is information with origin, not a violation. Quantities are no measure of quality. Import creates, sync previews and can be undone, deleted things go aside.
- What others do much better (tasks, cent-exact accounting), alfa_os connects, shows and hands over.
- Predecessors are a function template, not a code source: what works there is rebuilt here, nicer, in English code with Chrome components and tokens.
- Mail and settings are the measure: every area reshapes into their building blocks. Cake first, crumbs later.
- A gesture runs without a question; undo comes afterwards.
- Colour stays neutral until the owner asks for a colour world.
- Read Apple's documentation for the target macOS before work on windows, text fields or system features. System metrics are read from the system.

## Names

- `alfa_` names the app and its parts, `awa_` the actors; `alfa_can_` is a capability several areas use or a pack feeds. At most three words.
- Code is English, named by type and task, without prefix.
- Stored names stay; old names are translated on read.
- Assistant tools are verb_object in snake_case; a tool that only presents a card to confirm starts with `propose_`. What the user reads is German.
