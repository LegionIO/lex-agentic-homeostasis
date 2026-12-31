# lex-agentic-homeostasis

Domain consolidation gem for homeostasis, self-regulation, and internal state maintenance. Bundles 20 source extensions into one loadable unit under `Legion::Extensions::Agentic::Homeostasis`.

## Overview

**Gem**: `lex-agentic-homeostasis`
**Version**: 0.1.12
**Namespace**: `Legion::Extensions::Agentic::Homeostasis`

## Sub-Modules

| Sub-Module | Source Gem | Purpose |
|---|---|---|
| `Homeostasis::Core` | `lex-homeostasis` | Core regulation engine — seven setpoints, allostatic load, negative feedback |
| `Homeostasis::Homeostasis` | `lex-homeostasis` | Per-variable homeostatic tracking — create, perturb, correct cognitive variables |
| `Homeostasis::FatigueModel` | `lex-cognitive-fatigue-model` | Cognitive resource depletion curves across session time |
| `Homeostasis::Metabolism` | `lex-cognitive-metabolism` | Energy budget allocation and cognitive metabolic rate |
| `Homeostasis::Rhythm` | `lex-cognitive-rhythm` | Circadian-like cognitive rhythm — sinusoidal oscillators, peak/low tide |
| `Homeostasis::Tempo` | `lex-cognitive-tempo` | Processing speed modulation |
| `Homeostasis::Tide` | `lex-cognitive-tide` | Tidal pool maintenance — periodic tide cycle |
| `Homeostasis::Weathering` | `lex-cognitive-weathering` | Gradual wear on cognitive structures |
| `Homeostasis::Weather` | `lex-cognitive-weather` | Unpredictable environmental cognitive conditions |
| `Homeostasis::Pendulum` | `lex-cognitive-pendulum` | Oscillation between cognitive states |
| `Homeostasis::Cocoon` | `lex-cognitive-cocoon` | Protective withdrawal and recovery state |
| `Homeostasis::FossilFuel` | `lex-cognitive-fossil-fuel` | Stored energy from past experience |
| `Homeostasis::Hourglass` | `lex-cognitive-hourglass` | Time-based resource depletion tracking |
| `Homeostasis::Neuromodulation` | `lex-neuromodulation` | Dopamine/serotonin/norepinephrine/acetylcholine analogs |
| `Homeostasis::NeuralOscillation` | `lex-neural-oscillation` | Gamma/beta/alpha/theta/delta bands, cross-frequency coupling |
| `Homeostasis::Temporal` | `lex-temporal` | Temporal reasoning — event ordering, duration estimation |
| `Homeostasis::TemporalDiscounting` | `lex-temporal-discounting` | Hyperbolic discounting of future rewards |
| `Homeostasis::Surplus` | `lex-cognitive-surplus` | Excess cognitive capacity allocation |
| `Homeostasis::Tectonics` | `lex-cognitive-tectonics` | Deep structural cognitive shifts |
| `Homeostasis::Furnace` | `lex-cognitive-furnace` | High-intensity cognitive processing — ore to alloy smelting metaphor |

## Actors

| Actor | Default | Setting under `extensions.agentic.homeostasis.timers` | What It Does |
|-------|---------|------------------------------------------------------|--------------|
| `Core::Actor::Regulate` | 30s | `regulate_seconds` | Preserves the most recent modulation and load until a measured tick arrives |
| `Homeostasis::Actor::Correct` | 30s | `correct_seconds` | Corrects all out-of-tolerance cognitive variables |
| `FatigueModel::Actor::Update` | 60s | `fatigue_model_update_seconds` | Advances fatigue depletion curve |
| `Metabolism::Actor::Cycle` | 120s | `metabolism_cycle_seconds` | Runs all metabolic cycles |
| `Tempo::Actor::Adapt` | 60s | `tempo_adapt_seconds` | Adapts processing tempo to current load |
| `Tide::Actor::TideCycle` | 60s | `tide_cycle_seconds` | Executes tidal maintenance cycle |
| `Neuromodulation::Actor::Drift` | 30s | `neuromodulation_drift_seconds` | Applies neuromodulator drift |
| `NeuralOscillation::Actor::Tick` | 5s | `neural_oscillation_tick_seconds` | Advances oscillation bands |
| `Surplus::Actor::Replenish` | 60s | `surplus_replenish_seconds` | Replenishes cognitive surplus |
| `Tectonics::Actor::DriftTick` | 60s | `tectonics_drift_tick_seconds` | Advances tectonic drift |

## Installation

```ruby
gem 'lex-agentic-homeostasis'
```

## Regulation during a GAIA tick

The `regulate` operation on
`Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis`
uses `extensions.agentic.homeostasis.regulation`. For example, to respond more
strongly to measured prediction errors while reducing the correction for high
cognitive load, add these overrides to a LegionIO JSON settings file.

```json
{
  "extensions": {
    "agentic": {
      "homeostasis": {
        "regulation": {
          "gains": { "prediction_accuracy": 0.25, "cognitive_load": 0.2 },
          "setpoints": { "prediction_accuracy": { "target": 0.7, "tolerance": 0.1 } }
        }
      }
    }
  }
}
```

The next measured tick reads the current settings. A new target replaces the learned
target only for that subsystem. Gain and tolerance changes preserve learned
targets. An idle tick keeps the previous modulation and load. The regulator
uses measured accuracy and never substitutes prediction confidence. Only
subsystems with valid observations on this tick can adapt their learned targets.
Runner operations return a hash with an explicit `success` flag alongside their existing
result fields. A rejected mutation returns `success: false`; programming errors propagate
to the host instead of masquerading as a completed maintenance cycle.

Regulation health and load use the subsystems measured on that tick. With
no measurements, `regulate` returns `health_label: :unknown` and a nil
`regulation_health`. The overview keeps the last measured state.
`previous_cognitive_health` reports a prior scoped reflection separately.
Trust stability comes from measured `social_cognition.trust_drift`.
Memory health requires both a positive total and a completed pruning count.

The scheduler can call
`Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator.defer_preparation?(tick_result: result)`
after a tick. It uses the final elapsed time and budget, in seconds, even
if a slow phase used the whole budget before regulation. By default, load
above 80% (target plus tolerance) defers optional preparation when the
configured gain and dampening limit produce a correction above the signal
threshold. An absent measurement or the next cheap tick imposes no delay.
Spare capacity contributes to recovery. The cognitive load target stays
at the configured level so a series of short ticks cannot shrink the budget.
This decision leaves required input processing and existing checks alone.

| Key | Default and meaning |
| --- | --- |
| `setpoints`, `gains` | The [seven subsystem defaults](lib/legion/extensions/agentic/homeostasis/settings.rb) supply targets, tolerances and correction gains. A gain of zero disables correction for that subsystem. |
| `deadband_ratio`, `signal_threshold` | Ignore errors within 0.1 times the tolerance. Label corrections of magnitude at most 0.01 as `hold`. |
| `max_dampen`, `max_amplify`, `max_deviation` | The signed correction bounds are −0.5 and 0.5. Deviation ratios are capped at 3. Deployments can narrow these bounds. |
| `adaptation_alpha` | Move in-tolerance targets by 0.05 of the error when load is healthy. Zero disables adaptation. |
| `health` | The fraction of subsystems within tolerance determines the label. Lower bounds are `stable` 0.8, `compensating` 0.6, `strained` 0.4 and `dysregulated` 0.2. Below those bounds the label is `critical`. |
| `allostatic` | `accumulation` is 0.05 per unit of deviation and `decay_rate` is 0.02 per subsystem in tolerance. The upper bounds for `healthy`, `elevated` and high load are 0.3, 0.6 and 0.85. Load above the `critical` threshold of 0.85 is critical. |
| `history_limit`, `allostatic.history_limit` | Retain up to 100 measurements per subsystem and 200 load samples. Shorter limits apply on the next write. |

Omitted values keep their [defaults](lib/legion/extensions/agentic/homeostasis/settings.rb).
Use finite fractions between zero and one for targets, tolerances, gains,
rates and thresholds. Tolerances and deviation caps must be positive. History
limits must be positive integers. Unknown keys, reversed thresholds and
invalid bounds raise `ArgumentError` before changing the regulation state.

### Trend reports and timers

Set report windows under `extensions.agentic.homeostasis.trends`. A setpoint
uses the slope of the last `setpoint_window` observations (10) and a
`setpoint_threshold` of 0.01. Allostatic load compares the two halves of
`load_window` (20) using `load_threshold` (0.05). Recovery compares the first
and last of `recovery_window` samples (5). Each calculation requires
`minimum_samples` (3) and always needs at least two observations.

Set [actor intervals](#actors) under `extensions.agentic.homeostasis.timers`.
The host reads positive, finite seconds when it starts each timer. A partial
override such as `{"tempo_adapt_seconds": 90}` leaves all other timers unchanged.

## Cognitive variable correction

The correction timer acts on the hosted runner's variables. Each standalone
client has its own variables. Configure these keys under
`extensions.agentic.homeostasis.variables`.

| Key | Default and behavior |
| --- | --- |
| `category`, `setpoint`, `tolerance` | New variables start in `general` at 0.5 with tolerance 0.15. Explicit caller values take precedence. |
| `max_variables` | Keep 100 variables. Lowering this limit evicts the least balanced entries on the next creation. Zero pauses new entries and preserves existing variables. |
| `correction_rate`, `min_correction`, `max_correction` | New variables request 0.08. Each correction uses the current bounds, initially 0.01 to 0.3. A zero requested rate pauses that variable. A zero maximum pauses all corrections. |
| `drift_rate` | The drift operation reads this each time. The default is 0.02 and zero disables drift. |
| `min_balance_span`, `balance_tolerance_multiplier` | The balance score falls to zero at the larger of 0.5 and three times tolerance. |
| `balance_thresholds`, `deviation_thresholds` | Override individual lower bounds in the [label tables](lib/legion/extensions/agentic/homeostasis/settings.rb). For example, `balance_thresholds.stable` defaults to 0.6. |
| `report_limit`, `summary_limit` | Show five entries in the most-deviated report and three in the summary. Set either to zero for an empty list. |

```ruby
require 'legion/extensions/agentic/homeostasis/homeostasis/client'

client = Legion::Extensions::Agentic::Homeostasis::Homeostasis::Client.new
client.create_cognitive_variable(name: 'focus', initial_value: 0.9, setpoint: 0.5)
result = client.update_cognitive_homeostasis
# result[:corrected] is 1 with the default tolerance
```

## Autonomous model work

`Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget`
checks, reserves and settles one model call. It holds no per-caller state and
starts no worker. The caller supplies epoch seconds, one stable 64-character
lowercase hexadecimal digest of the agent, person and project, and a fresh
attempt ID in the same format. Use a transaction or a version check to serialize
updates. Commit an allowed reservation before dispatch and settle its matching
attempt against the latest saved state.

```ruby
require 'legion/extensions/agentic/homeostasis/metabolism/helpers/idle_budget'

scope = 'e' * 64
attempt_id = 'a' * 64
claim = Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget.idle_budget(
  scope: scope, now: 100, event: :reserve, attempt_id: attempt_id
)
raise claim[:reason].to_s unless claim[:allowed]

# This example has one caller. A host must persist the claim and reload it before settlement.
result = Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget.idle_budget(
  scope: scope, state: claim.fetch(:state), now: 101, event: :finish,
  attempt_id: attempt_id, outcome: :success
)
```

Every transition returns `allowed`, `reason`, `state`, `remaining` and `retry_at`.
`:check` reads availability without spending a slot. An accepted `:reserve`
charges immediately and returns its lease expiry in `retry_at`. A crash leaves
the debit in place. For `:finish`, `allowed` means the receipt was accepted.
Persist its returned state even on model failure. The next eligible time is
the later of budget availability and the cooldown, or `nil` if neither blocks.

### Idle budget settings

Override individual values under `extensions.agentic.homeostasis.idle_budget`.
The settings loader applies [defaults](lib/legion/extensions/agentic/homeostasis/settings.rb)
when the extension loads and replays them on reload, including for standalone callers.

| Key | Default | Effect |
| --- | ---: | --- |
| `capacity` | 6 | Maximum reservations in a rolling window |
| `window_seconds` | 300 | How long each debit counts |
| `lease_seconds` | 120 | Time to settle a reservation |
| `max_failures` | 7 | Maximum consecutive failures counted for backoff |
| `max_backoff_seconds` | 900 | Maximum cooldown |
| `backoff_seconds.busy` | 15 | Initial delay for a busy provider |
| `backoff_seconds.timeout` | 30 | Initial delay after a timeout |
| `backoff_seconds.provider_missing` | 120 | Initial delay when a provider is missing |
| `backoff_seconds.invalid_response` | 60 | Initial delay for an invalid response |
| `backoff_seconds.error` | 30 | Initial delay for other errors |

Use positive integers within the signed 64-bit range. A lease cannot exceed the
window. An invalid policy denies new work with `:invalid_settings`. Each consecutive
failure doubles the initial delay for that outcome until a limit applies. Success
clears the streak.

### Restoring a budget

Use `valid_idle_budget?(scope:, state:)` to check a saved snapshot. Begin with
`nil` only for a new scope. Version 1 snapshots use the original fixed values
shown above. Version 2 saves the policy that issued each reservation. The lease
and its settlement keep those terms through restarts and configuration changes.
The next check or reservation applies the current limits to the retained debits
and honors any existing cooldown. Lowering capacity can require multiple debits
to expire before another reservation. An invalid snapshot, a backwards clock or
a stale receipt preserves the original state and grants no work.

## Runtime logs

Legion’s logger carries the host’s correlation context. Debug events describe
the timer interval, available measurements and regulation thresholds. Info
events include the runner action, result and monotonic `duration_ms`. A tick
with `measured=0` has no usable observations. The regulator preserves its
previous load in that case.

The idle budget reports the remaining capacity and a decision such as
`reserved`, `in_flight` or `backoff`. Warnings distinguish rejected snapshots,
stale settlements and provider failures. A reservation grants an attempt.
Only a successful settlement confirms that the work finished successfully.

## Development

```bash
bundle install
bundle exec rspec
bundle exec rubocop
```

## License

MIT
