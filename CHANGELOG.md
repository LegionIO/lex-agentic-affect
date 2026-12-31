# Changelog

## [0.1.20] - 2026-12-31

### Fixed
- Propagate argument, constant-resolution and type programming errors from Appraisal and Somatic Marker runners while retaining native reporting for operational failures.
- Use fully qualified sibling helper and constant paths in the changed Affect runners and Flow detector.

## [0.1.19] - 2026-12-26

### Fixed
- Reject failed nested phases when filtering affect measurements, while preserving the top-level critical-error breaker report.
- Read all Affect timer intervals through each actor's injected settings receiver.
- Accept additive keywords on native Fatigue, Flow, Mood and Resilience actor selectors.
- Use concern-prefixed measurement helpers directly from the affected runners.

### Changed
- Use plain zero-argument `time` declarations for the decay actors.

## [0.1.18] - 2026-12-24

### Fixed
- Read the Empathy, Interoception, Regulation and Somatic Marker intervals from Legion Settings. Keep the original 300, 60, 60 and 30 second defaults and reject invalid intervals before scheduling.

## [0.1.17] - 2026-12-22
### Changed
- Emit one native `log.unknown` marker immediately before each structured reappraisal request. Include the input and system byte counts and configured output budget. Skipped calls emit no marker.
- Use native lazy logs to explain scoped valence scores, gut confidence, initiative pressure, regulation and outcome decisions. Report aggregate evidence counts without copying observations, identities, event text or goal IDs.
- Distinguish unavailable, disabled, malformed and accepted reappraisals. Keep idle timers quiet and route handled runner exceptions through `handle_exception`.

## [0.1.16] - 2026-12-22
### Fixed
- Measure domain familiarity from prior observations and the configured saturation count. The optional `domain_count:` input scores a caller's scoped history without reading or updating a shared baseline.
- Require independent supporting outcomes before reporting reliable gut confidence. Count repeated event IDs once, discard conflicting copies and reduce confidence for contrary outcomes. Existing calls still receive their descriptive signal and arousal.
- Skip empty or failed measurements so idle timers cannot cause fatigue, fabricate flow or change mood and resilience. Preserve active rest and recovery. Record interruptions before counting flow and use fractional utilization for integer timing samples.
- Dispatch Fatigue, Flow, Mood and Resilience updates through the normal runner with no task generation or relationship checks. Keep the existing intervals configurable under the respective `interval_seconds` settings.

### Added
- Configure `extensions.agentic.affect.emotion.gut.min_support` to require at least two distinct supporting events. The runner reports support and contradiction counts without exposing the identifiers.

## [0.1.15] - 2026-12-18
### Added
- Add the stateless `Affect::Helpers::InitiativeDrive.call` helper. It replays a bounded history of confirmed human benefit and can favor clarification after an uncertain inference or unexpected rejection.
- Configure the report window, signed success and failure signals, clarification bonus cap, optional LLM reappraisal and output token budget under `extensions.agentic.affect`. The cap cannot exceed 5%.

### Changed
- Move attention, partner absence, knowledge alerts, baseline adaptation, momentum and history retention to Affect defaults. Apply live overrides to reward, drive, reappraisal and resonance decisions. The initiative replay ceiling of 200 reports and bonus ceiling of 5% remain fixed.
- Configure the momentum decay and automatic reappraisal timer intervals at actor startup.
- Read urgency, importance, familiarity, signal defaults and gut confidence from `extensions.agentic.affect.emotion`. Configure `valence.source_urgency` and `valence.familiarity_saturation` in place of the former `SOURCE_URGENCY` and `FAMILIARITY_SATURATION` constants. Reject invalid weights and thresholds before changing emotional state.

### Fixed
- Register Affect defaults with `legion-settings` at load time. Keep partial profiles and concurrent overrides scoped to Affect across reloads and read the configured urgency for partner absence.
- Load the extension, initiative helper, emotion runners, reappraisal runner and resonance engine without a running LegionIO host.
- Send reappraisal through the normal structured LLM helper as an identified service. Skip recursive advisory review and debate while retaining policy checks, audit and metering.
- Report original operational exceptions through `handle_exception`. Keep supplied or mechanical appraisals when model settings cannot be read or inference is unavailable or invalid. Retry settings on the next event. Invalid configuration and programming errors still propagate.
- Preserve domain familiarity across observations and decay idle momentum toward rest. Pass the domain to `track_domain` as `domain:`.

## [0.1.14] - 2026-10-29
### Fixed
- Decay emotional momentum toward rest instead of introducing synthetic valence and arousal during idle maintenance.

## [0.1.13] - 2026-05-07
### Fixed
- Valence evaluation now lazily initializes and updates domain signal counts so familiarity scoring works in runner-host usage.

## [0.1.12] - 2026-04-22
### Added
- 6 new maintenance actors: Mood::Actor::UpdateMood (60s), Flow::Actor::UpdateFlow (30s), Fatigue::Actor::UpdateFatigue (60s), Resilience::Actor::UpdateResilience (120s), Regulation::Actor::RegulateEmotion (60s), Empathy::Actor::DecayModels (300s)
### Fixed
- Valence runner: `evaluate_valence` return hash includes both `:valence` and `:arousal` — previously missing `arousal` key caused GAIA drive synthesis errors
- Motivation runner extinction dependency guarded with comment documenting optional cross-extension coupling

## [0.1.11] - 2026-04-15

### Changed
- Set `mcp_tools?`, `mcp_tools_deferred?`, and `transport_required?` to `false` — this is an internal cognitive pipeline extension, not an LLM-callable tool and does not use AMQP transport directly

## [0.1.9] - 2026-03-31

### Fixed
- Reappraisal: `ReappraisalEngine.mechanical_appraisal` replaces the meaningless `"auto-reappraised via #{strategy}"` placeholder with strategy- and valence-bracket-specific text drawn from `MECHANICAL_REAPPRAISALS` (7 strategies × 3 valence brackets: `highly_negative`, `negative`, `neutral`)
- Reappraisal: `auto_reappraise` (engine) and `auto_reappraise_event` (runner) now use `mechanical_appraisal` as the LLM-unavailable fallback
- Flow spec: replaced non-asserting `consecutive_flow_ticks >= 0` assertion with meaningful checks — after 50 balanced ticks the state must be `:flow`, `deep_flow` must be `true`, and `consecutive_flow_ticks` must exceed `DEEP_FLOW_THRESHOLD` (20)

## [0.1.8] - 2026-03-31

### Added
- Valence: `:partner_absence` source urgency 0.2 added to `SOURCE_URGENCY`
- Valence: `ABSENCE_BASE_IMPORTANCE`, `ABSENCE_IMPORTANCE_SCALE`, `ABSENCE_MAX_IMPORTANCE` constants for logarithmic absence scaling
- Valence helper: `absence_importance(consecutive_misses)` — logarithmic importance scaling capped at 0.7
- Valence runner: `evaluate_partner_absence(consecutive_misses:)` — generates absence valence signal (urgency 0.2, novelty 0.1, familiarity 0.8, importance scales with misses)

## [0.1.7] - 2026-03-31

### Added
- Empathy: `MentalModel` tracks `bond_role` and `channel`; partners start with 0.8 confidence
- Empathy: `ModelStore#update_from_human_observation` processes GAIA partner observation hashes
- Empathy: `ModelStore` Apollo Local persistence — `dirty?`, `mark_clean!`, `to_apollo_entries`, `from_apollo`
- Empathy runner: `observe_human_observations(human_observations:)` processes GAIA-passed obs arrays
- CognitiveEmpathy runner: `process_human_observations(human_observations:)` — perspective tracking + contagion (partner virulence 0.3, unknown 0.05)
- Valence: `:direct_address` source urgency 0.8 added to `SOURCE_URGENCY`
- MoodState: Apollo Local persistence — `dirty?`, `mark_clean!`, `to_apollo_entries`, `from_apollo`
- `PersonalityState`: new class modeling Big Five OCEAN traits with Apollo Local persistence

## [0.1.6] - 2026-03-30

### Changed
- update to rubocop-legion 0.1.7, resolve all offenses

## [0.1.5] - 2026-03-26

### Changed
- fix remote_invocable? to use class method for local dispatch

## [0.1.4] - 2026-03-23

### Changed
- route llm calls through pipeline when available, add caller identity for attribution

## [0.1.3] - 2026-03-22

### Changed
- Add 7 runtime sub-gem dependencies to gemspec (legion-cache, legion-crypt, legion-data, legion-json, legion-logging, legion-settings, legion-transport)
- Replace stubbed spec_helper with real sub-gem helpers and proper Helpers::Lex wiring

## [0.1.1] - 2026-03-18

### Fixed
- Validate `channel` against `VITAL_CHANNELS` in `Interoception::BodyBudget#report_vital` — rejects unknown channel keys
- Validate `coping_type` against `COPING_TYPES` in `Appraisal::AppraisalEngine#add_coping_strategy` — rejects invalid coping types

## [0.1.0] - 2026-03-18

### Added
- Initial release as domain consolidation gem
- Consolidated source extensions into unified domain gem under `Legion::Extensions::Agentic::<Domain>`
- All sub-modules loaded from single entry point
- Full spec suite with zero failures
- RuboCop compliance across all files
