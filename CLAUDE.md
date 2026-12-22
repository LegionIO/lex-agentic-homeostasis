# lex-agentic-homeostasis

`Legion::Extensions::Agentic::Homeostasis` provides regulation, variable
correction, and idle work budgets. See the [module list](README.md#sub-modules)
for the other components.

## Regulation during a tick

`Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis`
receives `tick_results:` through `regulate`. The seven setpoints cover emotional
arousal, curiosity, cognitive load, memory health, prediction accuracy, trust
stability and attention breadth.

- Use measurements from completed phases. Preserve measured zeroes, skip
  failed phases and calculate fractional load from elapsed time and budget.
  Prediction confidence cannot substitute for measured accuracy.
- When no observations arrive, return empty signals and keep the previous
  load, modulation and learned targets. Adapt only measured subsystems.
- Only measured setpoints contribute to health, deviation and load. Use
  explicit trust drift, and keep previous cognitive health separate.
- Pass completed Tick results to
  `Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator.defer_preparation?`
  for optional preparation. A new tick supplies its own timing and budget.
- Use `modulation_for(subsystem:)`, `allostatic_status`, `regulation_overview`
  or `homeostasis_stats` to inspect the current state.

## Variable correction

`Legion::Extensions::Agentic::Homeostasis::Homeostasis::Runners::CognitiveHomeostasis`
owns its engine. Keep first access synchronized so the scheduled
`update_cognitive_homeostasis` sees variables registered through the same
runner. Each standalone client owns separate state.

Use `create_cognitive_variable` and `perturb_variable` to exercise correction.
Confirm that `out_of_range_report` reflects changes made by the timer.
See the [runner example](README.md#cognitive-variable-correction).

## Settings and timers

Read the [registered defaults](lib/legion/extensions/agentic/homeostasis/settings.rb)
under `extensions.agentic.homeostasis`. The `regulation`, `trends` and
`variables` sections control measurements, report windows and correction bounds.
Both `timers.regulate_seconds` and `timers.correct_seconds` default to 30.
The host reads these values when starting each [actor](README.md#actors).

## Idle work

`Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget`
evaluates an explicit scope, saved state and time. The caller serializes
updates, persists an allowed reservation before dispatch and settles only
the matching attempt. Preserve outstanding leases across settings changes.
See the [idle budget contract](README.md#autonomous-model-work).
