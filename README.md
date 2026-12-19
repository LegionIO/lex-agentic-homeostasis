# lex-agentic-homeostasis

Domain consolidation gem for homeostasis, self-regulation, and internal state maintenance. Bundles 20 source extensions into one loadable unit under `Legion::Extensions::Agentic::Homeostasis`.

## Overview

**Gem**: `lex-agentic-homeostasis`
**Version**: 0.1.11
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

| Actor | Interval | What It Does |
|-------|----------|--------------|
| `Core::Actor::Regulate` | Every 30s | Runs negative-feedback regulation across all seven setpoints |
| `Homeostasis::Actor::Correct` | Every 30s | Corrects all out-of-tolerance cognitive variables |
| `FatigueModel::Actor::Update` | Every 60s | Advances fatigue depletion curve |
| `Metabolism::Actor::Cycle` | Every 120s | Runs all metabolic cycles |
| `Tempo::Actor::Adapt` | Every 60s | Adapts processing tempo to current load |
| `Tide::Actors::TideCycle` | Every 60s | Executes tidal maintenance cycle |
| `Neuromodulation::Actors::Drift` | interval | Applies neuromodulator drift |
| `NeuralOscillation::Actors::Tick` | interval | Advances oscillation bands |
| `Surplus::Actors::Replenish` | interval | Replenishes cognitive surplus |
| `Tectonics::Actors::DriftTick` | interval | Advances tectonic drift |

## Installation

```ruby
gem 'lex-agentic-homeostasis'
```

## Autonomous model work

`Legion::Extensions::Agentic::Homeostasis::Metabolism.idle_budget` is a pure state transition. The host supplies epoch
seconds, a stable SHA-256 digest of the private agent, relationship and project
scope, and a fresh 64-character lowercase hexadecimal attempt ID per model call.
The host commits each reservation atomically before dispatch and settles the
matching ID afterwards. Use a transaction or version check to serialize callers.

```ruby
require 'legion/extensions/agentic/homeostasis/metabolism/idle_budget'

claim = Legion::Extensions::Agentic::Homeostasis::Metabolism.idle_budget(
  scope: scope, state: saved, now: now, event: :reserve, attempt_id: attempt_id
)
# Only send work after claim[:allowed] and a successful commit of claim[:state].
result = Legion::Extensions::Agentic::Homeostasis::Metabolism.idle_budget(
  scope: scope, state: latest, now: finished_at, event: :finish, attempt_id: attempt_id, outcome: :success
)
```

The rolling cap is six reservations per 300 seconds. Each reservation consumes
one slot even if the worker crashes. Its `retry_at` is the 120-second lease
expiry. `:check` reads availability without charging. A finish reports whether
the receipt was accepted in `allowed`. It returns the next eligible time in
`retry_at` when work must wait. Persist its new state even on model failure.

Initial cooldowns are 15 seconds for `:busy`, 30 for `:timeout` or `:error`,
60 for `:invalid_response` and 120 for `:provider_missing`. Consecutive
failures double the delay up to 900 seconds. Success clears the failure streak.
The host checks `valid_idle_budget?(scope:, state:)` on restore. Only a new
scope starts at nil. Invalid snapshots, a backwards clock and stale receipts
preserve the original state and grant no work.

## Development

```bash
bundle install
bundle exec rspec
bundle exec rubocop
```

## License

MIT
