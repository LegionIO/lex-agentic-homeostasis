# frozen_string_literal: true

module Legion
  module Extensions
    module Actors
      class Every # rubocop:disable Lint/EmptyClass
      end
    end
  end
end

$LOADED_FEATURES << 'legion/extensions/actors/every'

require 'legion/extensions/agentic/homeostasis/homeostasis/actors/correct'

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Homeostasis::Actor::Correct do
  subject(:actor) { described_class.new }

  it 'corrects variables on the owning runner without a client constructor' do
    runner = Module.new.extend(actor.runner_class)
    runner.create_cognitive_variable(name: 'focus', initial_value: 0.9, setpoint: 0.5, tolerance: 0.05)

    result = runner.public_send(actor.runner_function)
    expect(result).to include(success: true, corrected: 1)
    expect(result[:stats]).to include(total_variables: 1)
    expect(Module.new.extend(actor.runner_class).cognitive_homeostasis_stats).to include(total_variables: 0)
    expect(runner).not_to respond_to(:engine)
  end

  it 'allows manual dispatch on the declared runner module before host discovery' do
    expect(actor.runner_class.public_send(actor.runner_function)).to include(success: true, corrected: 0)
    expect(actor.runner_class).not_to respond_to(:engine)
  end

  describe '#runner_class' do
    it do
      expect(actor.runner_class).to eq Legion::Extensions::Agentic::Homeostasis::Homeostasis::Runners::CognitiveHomeostasis
    end
  end

  describe '#runner_function' do
    it { expect(actor.runner_function).to eq 'update_cognitive_homeostasis' }
  end

  describe '#time' do
    it { expect(actor.time).to eq 30 }

    it 'reads its interval from the homeostasis root and rejects nonpositive timers' do
      Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { timers: { correct_seconds: 12 } } } }) do
        expect(actor.time).to eq(12)
      end
      Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { timers: { correct_seconds: 0 } } } }) do
        expect { actor.time }.to raise_error(ArgumentError, /correct_seconds/)
      end
      expect(actor.time).to eq(30)
    end
  end

  describe '#run_now?' do
    it { expect(actor.run_now?).to be false }
  end

  describe '#use_runner?' do
    it { expect(actor.use_runner?).to be false }
  end

  describe '#check_subtask?' do
    it { expect(actor.check_subtask?).to be false }
  end

  describe '#generate_task?' do
    it { expect(actor.generate_task?).to be false }
  end
end
