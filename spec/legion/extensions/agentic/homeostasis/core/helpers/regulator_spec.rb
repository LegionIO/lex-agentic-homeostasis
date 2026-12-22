# frozen_string_literal: true

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator do
  subject(:regulator) { described_class.new }

  let(:default_points) { Legion::Extensions::Agentic::Homeostasis.default_settings[:regulation][:setpoints] }

  describe '.defer_preparation?' do
    let(:busy) { { success: true, elapsed: 9, budget: 10 } }

    it 'backs off on a series of busy ticks and recovers on the next cheap one' do
      busy.freeze
      5.times { expect(described_class.defer_preparation?(tick_result: busy)).to be(true) }
      expect(described_class.defer_preparation?(tick_result: busy.merge(elapsed: 8))).to be(false)
      expect(described_class.defer_preparation?(tick_result: busy.merge(elapsed: 0))).to be(false)
    end

    it 'uses final timing even if the budget expired before regulation' do
      tick = busy.merge(elapsed: 11, phases_skipped: [:homeostasis_regulation])
      expect(described_class.defer_preparation?(tick_result: tick)).to be(true)
    end

    it 'cannot block work without a valid measured tick' do
      samples = [nil, {}, busy.except(:elapsed), busy.merge(success: false), busy.merge(budget: 0),
                 busy.merge(elapsed: Float::NAN), busy.merge(budget: Float::INFINITY),
                 busy.merge(elapsed: '9'), busy.merge(elapsed: -1), busy.merge(budget: -1)]
      samples.each { |sample| expect(described_class.defer_preparation?(tick_result: sample)).to be(false) }
    end

    it 'uses the configured cognitive tolerance, gain, signal threshold and signed cap' do
      controls = [{ setpoints: { cognitive_load: { tolerance: 0.35 } } },
                  { gains: { cognitive_load: 0.0 } }, { signal_threshold: 0.2 }, { max_dampen: 0.0 }]
      controls.each do |policy|
        Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { regulation: policy } } }) do
          expect(described_class.defer_preparation?(tick_result: busy)).to be(false)
        end
      end
      expect(described_class.defer_preparation?(tick_result: busy)).to be(true)
    end
  end

  describe '#initialize' do
    it 'creates setpoints for all configured subsystems' do
      expect(regulator.setpoints.size).to eq(7)
    end

    it 'starts with empty signals' do
      expect(regulator.signals).to be_empty
    end
  end

  describe '#regulate' do
    it 'produces signals for provided observations' do
      signals = regulator.regulate(emotional_arousal: 0.8, curiosity_intensity: 0.9)
      expect(signals).to have_key(:emotional_arousal)
      expect(signals).to have_key(:curiosity_intensity)
    end

    it 'generates dampen signal when value is above setpoint' do
      signals = regulator.regulate(emotional_arousal: 0.9)
      expect(signals[:emotional_arousal][:type]).to eq(:dampen)
    end

    it 'generates amplify signal when value is below setpoint' do
      signals = regulator.regulate(emotional_arousal: 0.05)
      expect(signals[:emotional_arousal][:type]).to eq(:amplify)
    end

    it 'generates hold signal when value is at setpoint' do
      target = default_points[:emotional_arousal][:target]
      signals = regulator.regulate(emotional_arousal: target)
      expect(signals[:emotional_arousal][:type]).to eq(:hold)
    end

    it 'increments regulation count' do
      regulator.regulate(emotional_arousal: 0.5)
      expect(regulator.regulation_count).to eq(1)
    end

    it 'ignores unknown subsystems' do
      signals = regulator.regulate(nonexistent_system: 0.5)
      expect(signals).to be_empty
    end
  end

  describe '#regulation_health' do
    it 'returns 1.0 when all subsystems are at target' do
      targets = default_points.transform_values { |c| c[:target] }
      regulator.regulate(targets)
      expect(regulator.regulation_health).to eq(1.0)
    end

    it 'returns lower health when subsystems deviate' do
      regulator.regulate(emotional_arousal: 1.0, curiosity_intensity: 1.0, cognitive_load: 1.0)
      expect(regulator.regulation_health).to be < 1.0
    end
  end

  describe '#health_label' do
    it 'uses the five default health bands as more subsystems deviate' do
      { 0 => :stable, 2 => :compensating, 4 => :strained, 5 => :dysregulated, 6 => :critical }.each do |count, label|
        targets = default_points.transform_values { |point| point[:target] }
        deviations = targets.keys.first(count).to_h { |name| [name, name == :cognitive_load ? 1.0 : 0.0] }
        regulator.regulate(targets.merge(deviations))
        expect(regulator.health_label).to eq(label)
      end
    end

    it 'distinguishes missing readings from an observed target and drops stale deviations' do
      expect(regulator.regulation_health).to be_nil
      expect(regulator.health_label).to eq(:unknown)
      expect(regulator.worst_deviation).to be_nil
      regulator.regulate(cognitive_load: 1.0)
      expect(regulator.regulation_health).to eq(0.0)
      expect(regulator.health_label).to eq(:critical)
      regulator.regulate(emotional_arousal: 0.4)
      expect(regulator.regulation_health).to eq(1.0)
      expect(regulator.worst_deviation).to include(subsystem: :emotional_arousal)
      expect(regulator.measured_setpoints.keys).to eq([:emotional_arousal])
    end

    it 'returns :stable when all is well' do
      targets = default_points.transform_values { |c| c[:target] }
      regulator.regulate(targets)
      expect(regulator.health_label).to eq(:stable)
    end
  end

  describe '#worst_deviation' do
    it 'uses canonical subsystem order to settle measured ties regardless of incoming field order' do
      targets = default_points.transform_values { |point| point[:target] }
      regulator.regulate(targets.slice(:memory_health, :curiosity_intensity))
      expect(regulator.worst_deviation).to include(subsystem: :curiosity_intensity, deviation_ratio: 0.0)
    end

    it 'identifies the most deviated subsystem' do
      regulator.regulate(emotional_arousal: 1.0, curiosity_intensity: 0.5)
      worst = regulator.worst_deviation
      expect(worst[:subsystem]).to eq(:emotional_arousal)
    end
  end

  describe '#subsystem_status' do
    it 'returns nil for unknown subsystem' do
      expect(regulator.subsystem_status(:nonexistent)).to be_nil
    end

    it 'returns status for known subsystem' do
      regulator.regulate(emotional_arousal: 0.7)
      status = regulator.subsystem_status(:emotional_arousal)
      expect(status).to include(:name, :target, :tolerance, :signal)
    end
  end

  describe '#adapt_setpoints' do
    it 'adapts targets for in-tolerance setpoints' do
      targets = default_points.transform_values { |c| c[:target] + 0.1 }
      regulator.regulate(targets)
      original_target = regulator.setpoints[:emotional_arousal].target
      regulator.adapt_setpoints
      expect(regulator.setpoints[:emotional_arousal].target).not_to eq(original_target)
    end
  end

  describe '#to_h' do
    it 'returns a complete state hash' do
      h = regulator.to_h
      expect(h).to include(:setpoints, :signals, :regulation_count, :health, :health_label)
    end
  end
end
