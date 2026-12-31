# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Tectonics
          module Runners
            module CognitiveTectonics
              include Legion::Logging::Helper
              extend self

              include Legion::Extensions::Helpers::Lex if defined?(Legion::Extensions::Helpers::Lex)

              def create_plate(domain: nil, content: nil, mass: 0.5, drift_vector: nil, position: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[tectonics] action=#{__method__} custom_engine=#{!engine.nil?}")
                raise ArgumentError, 'domain is required'  if domain.nil?
                raise ArgumentError, 'content is required' if content.nil?

                reply = tectonic_engine(engine).create_plate(
                  domain:       domain,
                  content:      content,
                  mass:         mass,
                  drift_vector: drift_vector,
                  position:     position
                )
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[tectonics] action=#{__method__} reason=operation_failed") unless reply[:success]
                log.info("[tectonics] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def drift_tick(delta_t: 1.0, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[tectonics] action=#{__method__} custom_engine=#{!engine.nil?}")
                reply = tectonic_engine(engine).drift_tick!(delta_t)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[tectonics] action=#{__method__} reason=operation_failed") unless reply[:success]
                log.info("[tectonics] action=#{__method__} moved=#{reply[:plates_moved]} collisions=#{reply[:collisions_detected]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def resolve_collision(plate_a_id: nil, plate_b_id: nil, boundary_type: :convergent, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[tectonics] action=#{__method__} custom_engine=#{!engine.nil?}")
                raise ArgumentError, 'plate_a_id is required' if plate_a_id.nil?
                raise ArgumentError, 'plate_b_id is required' if plate_b_id.nil?

                reply = tectonic_engine(engine).resolve_collision(
                  plate_a_id:    plate_a_id,
                  plate_b_id:    plate_b_id,
                  boundary_type: boundary_type
                )
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[tectonics] action=#{__method__} reason=operation_failed") unless reply[:success]
                log.info("[tectonics] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def trigger_earthquake(plate_id: nil, magnitude: 1.0, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[tectonics] action=#{__method__} custom_engine=#{!engine.nil?}")
                raise ArgumentError, 'plate_id is required' if plate_id.nil?

                reply = tectonic_engine(engine).trigger_earthquake(plate_id: plate_id, magnitude: magnitude)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[tectonics] action=#{__method__} reason=operation_failed") unless reply[:success]
                log.info("[tectonics] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def tectonic_status(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[tectonics] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng    = tectonic_engine(engine)
                report = eng.tectonic_report
                reply = { success: true }.merge(report)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tectonics] action=#{__method__} active=#{report[:active_plates]} faults=#{report[:active_faults]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              private

              def tectonic_engine(engine)
                engine || @tectonic_engine ||= Legion::Extensions::Agentic::Homeostasis::Tectonics::Helpers::TectonicEngine.new
              end
            end
          end
        end
      end
    end
  end
end
