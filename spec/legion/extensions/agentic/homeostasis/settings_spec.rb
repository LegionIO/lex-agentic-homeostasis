# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/settings'

RSpec.describe Legion::Extensions::Agentic::Homeostasis, '.default_settings' do
  let(:regulation) { described_class.default_settings[:regulation] }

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
