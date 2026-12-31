# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module NeuralOscillation
          module Runners
            module NeuralOscillation
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def add_oscillator(id:, domain: :general, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neural_oscillation] add: id=#{id} domain=#{domain}")
                osc = network.add_oscillator(id: id, domain: domain)
                reply = if osc
                          { success: true, oscillator: osc.to_h }
                        else
                          { success: false, reason: :limit_reached }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[neural_oscillation] action=#{__method__} reason=#{reply[:reason]}") unless reply[:success]
                log.info("[neural_oscillation] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def activate_band(oscillator_id:, band:, amount: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                amt = amount || Legion::Extensions::Agentic::Homeostasis::NeuralOscillation::Helpers::Constants::DEFAULT_POWER
                log.debug("[neural_oscillation] activate: osc=#{oscillator_id} band=#{band}")
                osc = network.activate_band(oscillator_id: oscillator_id, band: band.to_sym, amount: amt)
                reply = if osc
                          { success: true, oscillator: osc.to_h }
                        else
                          { success: false, reason: :not_found }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[neural_oscillation] action=#{__method__} reason=#{reply[:reason]}") unless reply[:success]
                log.info("[neural_oscillation] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def suppress_band(oscillator_id:, band:, amount: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                amt = amount || Legion::Extensions::Agentic::Homeostasis::NeuralOscillation::Helpers::Constants::DEFAULT_POWER
                log.debug("[neural_oscillation] suppress: osc=#{oscillator_id} band=#{band}")
                osc = network.suppress_band(oscillator_id: oscillator_id, band: band.to_sym, amount: amt)
                reply = if osc
                          { success: true, oscillator: osc.to_h }
                        else
                          { success: false, reason: :not_found }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[neural_oscillation] action=#{__method__} reason=#{reply[:reason]}") unless reply[:success]
                log.info("[neural_oscillation] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def couple_oscillators(oscillator_a:, oscillator_b:, band:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neural_oscillation] couple: #{oscillator_a}<->#{oscillator_b} band=#{band}")
                c = network.couple(oscillator_a: oscillator_a, oscillator_b: oscillator_b, band: band.to_sym)
                reply = if c
                          { success: true, coupling: c.to_h }
                        else
                          { success: false, reason: :invalid_pair }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[neural_oscillation] action=#{__method__} reason=#{reply[:reason]}") unless reply[:success]
                log.info("[neural_oscillation] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def decouple_oscillators(oscillator_a:, oscillator_b:, band:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neural_oscillation] decouple: #{oscillator_a}<->#{oscillator_b}")
                removed = network.decouple(oscillator_a: oscillator_a, oscillator_b: oscillator_b, band: band.to_sym)
                reply = { success: removed }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[neural_oscillation] action=#{__method__} reason=not_coupled") unless removed
                log.info("[neural_oscillation] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def global_rhythm(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                rhythm = network.global_rhythm
                state = network.cognitive_state
                log.debug("[neural_oscillation] rhythm=#{rhythm} state=#{state}")
                reply = { success: true, rhythm: rhythm, cognitive_state: state, synchrony: network.network_synchrony.round(4) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neural_oscillation] action=#{__method__} synchrony=#{reply[:synchrony]} state=#{state} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def synchrony_for_band(band:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neural_oscillation] action=#{__method__} scope=band")
                level = network.synchrony_for(band: band.to_sym)
                reply = { success: true, band: band.to_sym, synchrony: level.round(4) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neural_oscillation] action=#{__method__} synchrony=#{reply[:synchrony]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def desynchronize_band(band:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neural_oscillation] desync band=#{band}")
                network.desynchronize(band: band.to_sym)
                reply = { success: true, band: band.to_sym }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neural_oscillation] action=#{__method__} result=desynchronized duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def update_neural_oscillations(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neural_oscillation] action=#{__method__} operation=advance_network")
                log.debug('[neural_oscillation] tick')
                network.tick
                reply = { success: true, rhythm: network.global_rhythm, oscillators: network.oscillators.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neural_oscillation] action=#{__method__} oscillators=#{reply[:oscillators]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def neural_oscillation_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug('[neural_oscillation] stats')
                reply = { success: true, stats: network.to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neural_oscillation] action=#{__method__} result=reported duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def network
                @network ||= Legion::Extensions::Agentic::Homeostasis::NeuralOscillation::Helpers::OscillationNetwork.new
              end
            end
          end
        end
      end
    end
  end
end
