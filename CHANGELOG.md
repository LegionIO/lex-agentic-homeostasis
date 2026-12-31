# Changelog

## [0.1.12] - 2026-12-22
### Added
- Configure all ten Homeostasis actor intervals in `extensions.agentic.homeostasis.timers`. Preserve the existing schedule and reject invalid durations before scheduling.
- Log timer intervals, runner decisions and elapsed milliseconds through Legion. Distinguish normal budget deferrals from invalid reservations and failed provider work.
- Use the completed tick’s measured time and budget to defer optional preparation while overloaded. The next cheap tick can resume preparation immediately. The decision uses existing cognitive load settings.

### Fixed
- Return explicit runner success values without removing existing result fields, and propagate programming errors instead of reporting a successful timer cycle.
- Use fully qualified sibling constants throughout the changed runner surface and reject malformed timer settings consistently.
- Count only current measurements for regulation health, deviation and allostatic load. Empty ticks report unknown health and preserve previous measured state.
- Treat spare time as available capacity and keep the cognitive load target at its configured level.
- Keep previous cognitive health separate from measured social trust drift. Require explicit pruning counts for memory health and skip deferred or incomplete observations.

## [0.1.11] - 2026-12-18
### Added
- Configure variable capacity, category, setpoints, tolerances, correction bounds, drift, scoring thresholds and report lengths under `extensions.agentic.homeostasis.variables`. A zero correction rate or maximum pauses correction.
- Configure setpoint and load trend windows and thresholds under `extensions.agentic.homeostasis.trends`. Set the regulation and correction intervals under `extensions.agentic.homeostasis.timers`.
- Accept a named `observed_value:` in `Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Setpoint#update` while retaining the original single observation argument.
- Configure GAIA regulation targets, gains, thresholds, adaptation, load and history limits under `extensions.agentic.homeostasis.regulation`. All numeric defaults for these settings live in `Legion::Extensions::Agentic::Homeostasis.default_settings`. Changes apply on the next measured tick without resetting unaffected learned targets.
- Put `idle_budget` and `valid_idle_budget?` on the stateless `Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget` helper. Require `legion/extensions/agentic/homeostasis/metabolism/helpers/idle_budget`.
- Configure rolling capacity, window, lease, failure streak and per-outcome backoff through `extensions.agentic.homeostasis.idle_budget`. Invalid settings deny new reservations.
- Restore version 1 snapshots under their original terms. Version 2 retains the issuing policy so a live reservation or cooldown can survive settings changes.

### Dependencies
- Require `legion-settings` 1.4.5 or later for nested extension settings and native default merging.

### Fixed
- Register extension defaults with the settings loader so partial overrides, reloads and standalone GAIA calls use the same settings. Preserve the original terms of issued budget leases.
- Skip invalid phase measurements and adapt only the targets measured on the current tick.
- Include `success` in regulation and variable reports. Invalid variable categories return `success: false`.
- Let the correction timer use the same engine as the variable runner without requiring a client constructor. Standalone clients retain their own engines.
- Homeostasis now uses observed prediction accuracy, ignores empty or failed measurements and never treats confidence as measured accuracy.
- Load the regulator and its supporting models when the runner is required independently.
- Retain the 0.1.10 fixes for idle maintenance and integer timing measurements in local builds.

## [0.1.10] - 2026-10-29
### Fixed
- Preserve homeostatic state and the last valid modulation during observation-free maintenance instead of replaying stale observations.
- Use fractional division for integer elapsed/budget measurements so high cognitive load produces the correct regulation signal.

## [0.1.9] - 2026-06-01
### Fixed
- HomeostasisEngine#prune_if_needed now removes the worst variable (min_by) instead of the best (max_by) — system was discarding healthiest variables and keeping the worst
- AllostaticLoad#reset now resets @peak_load alongside @load, preventing stale peak values after recovery
- FurnaceEngine#smelt now caps @alloy_history at MAX_ALLOY_HISTORY (500), preventing unbounded memory growth

## [0.1.8] - 2026-04-22
### Fixed
- Tempo Adapt actor now calls `run_tempo_adaptation` instead of read-only `tempo_report`
- CognitiveFatigueModel only rests depleted channels (below REST_THRESHOLD) instead of all channels
### Added
- HomeostasisCore regulate actor (30s) — the cross-extension allostatic regulation cycle now fires autonomously
- CognitiveHomeostasis correct actor (30s), FatigueModel update actor (60s), Metabolism cycle actor (120s)

## [0.1.7] - 2026-04-15
### Changed
- Set `mcp_tools?`, `mcp_tools_deferred?`, and `transport_required?` to `false` — internal cognitive pipeline extension

## [0.1.6] - 2026-04-06

### Fixed
- fix extract_attention to read correct filter_signals output keys for attention breadth calculation

## [0.1.5] - 2026-03-30

### Changed
- update to rubocop-legion 0.1.7, resolve all offenses

## [0.1.4] - 2026-03-26

### Changed
- fix remote_invocable? to use class method for local dispatch

## [0.1.3] - 2026-03-22

### Changed
- Add 7 runtime dependencies (legion-cache, legion-crypt, legion-data, legion-json, legion-logging, legion-settings, legion-transport) to gemspec
- Update spec_helper to require and include real sub-gem helpers in Helpers::Lex and actor stubs (TIER 1 migration)

## [0.1.2] - 2026-03-18

### Changed
- Enforce VARIABLE_CATEGORIES validation in HomeostasisEngine#create_variable (returns nil for invalid category)
- Add :general to VARIABLE_CATEGORIES to support default category value
- Enforce RHYTHM_TYPES validation in RhythmEngine#add_rhythm (returns nil for invalid rhythm_type)
- Enforce COGNITIVE_DIMENSIONS validation in RhythmEngine#add_rhythm (returns nil for invalid dimension)

## [0.1.1] - 2026-03-18

### Changed
- Enforce COCOON_TYPES validation in Incubator#create_cocoon (returns nil for invalid type)

## [0.1.0] - 2026-03-18

### Added
- Initial release as domain consolidation gem
- Consolidated source extensions into unified domain gem under `Legion::Extensions::Agentic::<Domain>`
- All sub-modules loaded from single entry point
- Full spec suite with zero failures
- RuboCop compliance across all files
