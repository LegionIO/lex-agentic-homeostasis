# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/metabolism/helpers/idle_budget'

RSpec.describe Legion::Extensions::Agentic::Homeostasis do
  let(:logger) { instance_spy(Legion::Logging::TaggedLogger) }

  it 'reports measured regulation without claiming a measurement for an empty tick' do
    runner = Legion::Extensions::Agentic::Homeostasis::Core::Client.new
    allow(runner).to receive(:log).and_return(logger)
    result = runner.regulate(tick_results: {})
    expect(result).to include(success: true, subsystems_regulated: 0)
    expect(logger).to have_received(:debug).with(include('action=regulate tick_fields=0'))
    expect(logger).to have_received(:info).with(match(/action=regulate measured=0 health=unknown duration_ms=\d/))
  end

  it 'distinguishes normal in-flight deferral from rejection and a failed settlement' do
    budget = Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget
    allow(budget).to receive(:log).and_return(logger)
    input = { scope: 'a' * 64, attempt_id: 'b' * 64, now: 100 }
    reservation = budget.idle_budget(**input)
    saved = reservation.fetch(:state)
    expect(budget.idle_budget(**input, state: saved, event: :check)).to include(reason: :in_flight)
    expect(logger).to have_received(:info).with(match(/reason=in_flight remaining=\d+ duration_ms=\d/))
    expect(logger).not_to have_received(:warn)
    budget.idle_budget(**input, state: {}, event: :check)
    budget.idle_budget(**input, state: saved, event: :finish, outcome: :timeout)
    expect(logger).to have_received(:warn).with(include('reason=invalid_state'))
    expect(logger).to have_received(:warn).with(include('reason=finished', 'outcome=timeout'))
    expect(logger).not_to have_received(:info).with(include(input[:scope]))
  end

  it 'logs the pressure decision and reports a failed lookup without changing the result' do
    regulator = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator
    client = Legion::Extensions::Agentic::Homeostasis::Homeostasis::Client.new
    allow(regulator).to receive(:log).and_return(logger)
    allow(client).to receive(:log).and_return(logger)
    expect(regulator.defer_preparation?(tick_result: { success: true, elapsed: 9, budget: 10 })).to be(true)
    expect(logger).to have_received(:debug).with(include('load=0.9', 'target=', 'tolerance='))
    expect(logger).to have_received(:info).with(include('deferred=true duration_ms='))
    expect(client.correct_variable(variable_id: 'missing')).to include(success: false, error: 'variable not found')
    expect(logger).to have_received(:warn).with(include('action=correct_variable reason=variable_not_found'))
  end
end
