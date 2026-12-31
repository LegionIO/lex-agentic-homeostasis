# frozen_string_literal: true

require 'open3'
require 'rbconfig'
require 'legion/extensions/agentic/homeostasis/settings'

RSpec.describe Legion::Extensions::Agentic::Homeostasis, '.default_settings' do
  let(:regulation) { described_class.default_settings[:regulation] }

  it 'registers defaults before discovery and preserves partial file overrides and siblings through reload' do
    output, status = Open3.capture2e({ 'LEGION_DNS_BOOTSTRAP' => 'false' }, RbConfig.ruby, '-Ilib', '-e', <<~RUBY)
      require 'tempfile'
      require 'legion/settings'

      Tempfile.create(['homeostasis', '.json']) do |file|
        overrides = { idle_budget: { capacity: 2 }, regulation: { gains: { cognitive_load: 0 } }, timers: { tempo_adapt_seconds: 19 } }
        agentic = { homeostasis: overrides, sibling: { enabled: false } }
        File.write(file.path, Legion::JSON.dump({ extensions: { agentic: agentic } }))
        Legion::Settings.load(config_file: file.path)
        require 'legion/extensions/agentic/homeostasis/metabolism/helpers/idle_budget'
        require 'legion/extensions/agentic/homeostasis/core/runners/homeostasis'

        budget = Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget
        runner = Object.new.extend(Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis)
        tick = { elapsed: 9, budget: 10 }
        timers = Legion::Extensions::Agentic::Homeostasis.settings[:timers]
        abort unless timers.values_at(:tempo_adapt_seconds, :tide_cycle_seconds) == [19, 60]
        abort unless budget.idle_budget(scope: 'a' * 64, event: :check, now: 2)[:remaining] == 2
        abort unless runner.regulate(tick_results: tick)[:signals][:cognitive_load][:direction].zero?
        abort unless Legion::Settings[:extensions][:agentic][:sibling][:enabled] == false

        agentic[:homeostasis] = { regulation: { gains: { cognitive_load: 0.25 } } }
        File.write(file.path, Legion::JSON.dump({ extensions: { agentic: agentic } }))
        Legion::Settings.reload!
        abort unless Legion::Extensions::Agentic::Homeostasis.settings[:timers][:tempo_adapt_seconds] == 60
        abort unless budget.idle_budget(scope: 'a' * 64, event: :check, now: 2)[:remaining] == 6
        abort unless runner.regulate(tick_results: tick)[:signals][:cognitive_load][:direction].round(3) == -0.075
        abort unless Legion::Settings[:extensions][:agentic][:sibling][:enabled] == false
      end
    RUBY
    expect(status).to be_success, output
  end

  it 'keeps concurrent budgets and regulation gains scoped to each caller' do
    clients = [1, 2].map do |capacity|
      Thread.new do
        overrides = { idle_budget: { capacity: capacity }, regulation: { gains: { cognitive_load: capacity * 0.1 } } }
        Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: overrides } }) do
          result = Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget.idle_budget(
            scope: 'c' * 64, event: :check, now: 100
          )
          runner = Legion::Extensions::Agentic::Homeostasis::Core::Client.new
          tick = runner.regulate(tick_results: { elapsed: 9, budget: 10 })
          [result[:remaining], tick[:signals][:cognitive_load][:direction].round(2)]
        end
      end
    end
    expect(clients.map(&:value)).to eq([[1, -0.03], [2, -0.06]])
    expect(described_class.settings[:idle_budget][:capacity]).to eq(6)
    expect(described_class.settings[:regulation][:gains][:cognitive_load]).to eq(0.4)
  end

  it 'defines variable bounds, classification thresholds, reports and timing at the extension root' do
    defaults = described_class.default_settings
    expect(defaults[:variables]).to eq(
      category: :general, max_variables: 100, setpoint: 0.5, tolerance: 0.15,
      correction_rate: 0.08, min_correction: 0.01, max_correction: 0.3, drift_rate: 0.02,
      report_limit: 5, summary_limit: 3, min_balance_span: 0.5, balance_tolerance_multiplier: 3.0,
      balance_thresholds: { optimal: 0.8, stable: 0.6, normal: 0.4, strained: 0.2 },
      deviation_thresholds: { extreme: 0.75, major: 0.5, moderate: 0.25, minor: 0.1 }
    )
    expect(defaults[:timers]).to eq(
      regulate_seconds: 30, correct_seconds: 30, fatigue_model_update_seconds: 60, metabolism_cycle_seconds: 120,
      neural_oscillation_tick_seconds: 5, neuromodulation_drift_seconds: 30, surplus_replenish_seconds: 60,
      tectonics_drift_tick_seconds: 60, tempo_adapt_seconds: 60, tide_cycle_seconds: 60
    )
    expect(defaults[:trends]).to eq(minimum_samples: 3, setpoint_window: 10, setpoint_threshold: 0.01,
                                    load_window: 20, load_threshold: 0.05, recovery_window: 5)
  end

  it 'provides the original target, tolerance and gain for each regulated subsystem' do
    names = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SUBSYSTEM_NAMES
    expect(regulation[:setpoints].keys).to eq(names)
    expect(regulation[:gains].keys).to eq(names)
    expected = {
      emotional_arousal:   [0.4, 0.2, 0.3],
      curiosity_intensity: [0.5, 0.25, 0.2],
      cognitive_load:      [0.6, 0.2, 0.4],
      memory_health:       [0.7, 0.15, 0.1],
      prediction_accuracy: [0.6, 0.2, 0.15],
      trust_stability:     [0.7, 0.15, 0.1],
      attention_breadth:   [0.5, 0.2, 0.2]
    }
    expected.each do |name, (target, tolerance, gain)|
      expect(regulation[:setpoints][name]).to eq(target: target, tolerance: tolerance)
      expect(regulation[:gains][name]).to eq(gain)
    end
  end

  it 'retains the regulation limits and ordered health and load thresholds' do
    expect(regulation).to include(deadband_ratio: 0.1, signal_threshold: 0.01, max_deviation: 3.0, adaptation_alpha: 0.05,
                                  max_dampen: -0.5, max_amplify: 0.5, history_limit: 100)
    expect(regulation[:health]).to eq(stable: 0.8, compensating: 0.6, strained: 0.4, dysregulated: 0.2)
    expect(regulation[:allostatic]).to eq(healthy: 0.3, elevated: 0.6, critical: 0.85,
                                          decay_rate: 0.02, accumulation: 0.05, history_limit: 200)
  end

  it 'never shares a mutable settings hash across callers or with the version 1 budget' do
    config = described_class.default_settings
    config[:regulation][:setpoints][:prediction_accuracy][:target] = 0.9
    config[:regulation][:gains][:cognitive_load] = 0.0
    config[:regulation][:health][:stable] = 0.95
    config[:regulation][:allostatic][:critical] = 0.99
    config[:idle_budget][:backoff_seconds][:busy] = 1

    fresh = described_class.default_settings
    expect(fresh[:regulation][:setpoints][:prediction_accuracy][:target]).to eq(0.6)
    expect(fresh[:regulation][:gains][:cognitive_load]).to eq(0.4)
    expect(fresh[:regulation][:health][:stable]).to eq(0.8)
    expect(fresh[:regulation][:allostatic][:critical]).to eq(0.85)
    expect(fresh[:idle_budget][:backoff_seconds][:busy]).to eq(15)
    expect(Legion::Extensions::Agentic::Homeostasis::V1_IDLE_BUDGET[:backoff_seconds]).to be_frozen
  end
end
