# frozen_string_literal: true

$LOADED_FEATURES << 'legion/extensions/actors/every'

require 'legion/extensions/agentic/homeostasis/core/actors/regulate'
require 'legion/extensions/agentic/homeostasis/homeostasis/actors/correct'
require 'legion/extensions/agentic/homeostasis/fatigue_model/actors/update'
require 'legion/extensions/agentic/homeostasis/metabolism/actors/cycle'
require 'legion/extensions/agentic/homeostasis/neural_oscillation/actors/tick'
require 'legion/extensions/agentic/homeostasis/neuromodulation/actors/drift'
require 'legion/extensions/agentic/homeostasis/surplus/actors/replenish'
require 'legion/extensions/agentic/homeostasis/tectonics/actors/drift_tick'
require 'legion/extensions/agentic/homeostasis/tempo/actors/adapt'
require 'legion/extensions/agentic/homeostasis/tide/actors/tide_cycle'

RSpec.describe Legion::Extensions::Agentic::Homeostasis do
  [
    [Legion::Extensions::Agentic::Homeostasis::Core::Actor::Regulate, :timers, :regulate_seconds, 30],
    [Legion::Extensions::Agentic::Homeostasis::Homeostasis::Actor::Correct, :timers, :correct_seconds, 30],
    [Legion::Extensions::Agentic::Homeostasis::FatigueModel::Actor::Update, :timers, :fatigue_model_update_seconds, 60],
    [Legion::Extensions::Agentic::Homeostasis::Metabolism::Actor::Cycle, :timers, :metabolism_cycle_seconds, 120],
    [Legion::Extensions::Agentic::Homeostasis::NeuralOscillation::Actor::Tick, :timers, :neural_oscillation_tick_seconds, 5],
    [Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Actor::Drift, :timers, :neuromodulation_drift_seconds, 30],
    [Legion::Extensions::Agentic::Homeostasis::Surplus::Actor::Replenish, :timers, :surplus_replenish_seconds, 60],
    [Legion::Extensions::Agentic::Homeostasis::Tectonics::Actor::DriftTick, :timers, :tectonics_drift_tick_seconds, 60],
    [Legion::Extensions::Agentic::Homeostasis::Tempo::Actor::Adapt, :timers, :tempo_adapt_seconds, 60],
    [Legion::Extensions::Agentic::Homeostasis::Tide::Actor::TideCycle, :timers, :tide_cycle_seconds, 60]
  ].each do |timer, section, key, default|
    describe "#{section}.#{key}" do
      subject(:actor) { timer.allocate }

      it 'uses the configured interval without changing the default or dispatch policy' do
        expect(actor.time).to eq(default)
        policy = { section => { key => 17.5 } }
        Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: policy } }) do
          expect(actor.time).to eq(17.5)
          expect(actor.use_runner?).to be(false)
          expect(actor.runner_class.public_method_defined?(actor.runner_function)).to be(true)
        end
        expect(actor.time).to eq(default)
      end

      it 'rejects invalid intervals before starting the timer' do
        [nil, false, '17', 0, -1, Float::INFINITY, Float::NAN].each do |value|
          policy = { section => { key => value } }
          Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: policy } }) do
            expect { actor.time }.to raise_error(ArgumentError, /#{key}/)
          end
        end
      end

      it 'rejects a malformed settings section' do
        Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { section => false } } }) do
          expect { actor.time }.to raise_error(ArgumentError, /#{key}/)
        end
      end
    end
  end
end
