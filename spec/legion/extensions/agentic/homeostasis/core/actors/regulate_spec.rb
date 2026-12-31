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

require 'legion/extensions/agentic/homeostasis/core/actors/regulate'

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Core::Actor::Regulate do
  subject(:actor) { described_class.new }

  describe '#runner_class' do
    it { expect(actor.runner_class).to eq Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis }
  end

  describe '#runner_function' do
    it { expect(actor.runner_function).to eq 'regulate' }
  end

  describe '#time' do
    it { expect(actor.time).to eq 30 }

    it 'reads its interval from the homeostasis root and rejects nonpositive timers' do
      logger = instance_spy(Legion::Logging::TaggedLogger)
      allow(actor).to receive(:log).and_return(logger)
      Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { timers: { regulate_seconds: 12 } } } }) do
        expect(actor.time).to eq(12)
      end
      expect(logger).to have_received(:debug).with(include('function=regulate interval_seconds=12'))
      Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { timers: { regulate_seconds: 0 } } } }) do
        expect { actor.time }.to raise_error(ArgumentError, /regulate_seconds/)
      end
      expect(logger).to have_received(:warn).with(include('function=regulate reason=invalid_interval'))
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
