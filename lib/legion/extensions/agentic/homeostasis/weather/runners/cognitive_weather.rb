# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Weather
          module Runners
            module CognitiveWeather
              include Legion::Logging::Helper
              extend self

              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def create_front(front_type: :warm, domain: 'default', pressure: 0.5,
                               temperature: 0.5, humidity: 0.5, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng   = engine || weather_engine
                front = eng.create_front(
                  front_type:  front_type.to_sym,
                  domain:      domain,
                  pressure:    pressure.to_f,
                  temperature: temperature.to_f,
                  humidity:    humidity.to_f
                )
                reply = if front
                          log.debug("[cognitive_weather] front created: type=#{front_type} " \
                                    "domain=#{domain} pressure=#{pressure}")
                          { success: true, front: front.to_h }
                        else
                          log.warn('[cognitive_weather] create_front: MAX_FRONTS reached')
                          { success: false, reason: :max_fronts_reached }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weather] action=#{__method__} created=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def brew_storm(front_id:, condition: :stormy, intensity: 0.5, coverage: 0.5, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng   = engine || weather_engine
                storm = eng.brew_storm(
                  front_id:  front_id.to_s,
                  condition: condition.to_sym,
                  intensity: intensity.to_f,
                  coverage:  coverage.to_f
                )
                reply = if storm
                          log.debug("[cognitive_weather] storm brewed: condition=#{condition} " \
                                    "intensity=#{intensity} front=#{front_id}")
                          { success: true, storm: storm.to_h }
                        else
                          log.warn('[cognitive_weather] brew_storm: front not found or MAX_STORMS reached')
                          { success: false, reason: :brew_failed }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weather] action=#{__method__} created=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def intensify(storm_id:, rate: Legion::Extensions::Agentic::Homeostasis::Weather::Helpers::Constants::PRESSURE_CHANGE_RATE, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng   = engine || weather_engine
                storm = eng.intensify_storm(storm_id: storm_id.to_s, rate: rate.to_f)
                reply = if storm
                          log.debug("[cognitive_weather] storm intensified: id=#{storm_id} " \
                                    "intensity=#{storm.intensity.round(3)} raging=#{storm.raging?}")
                          { success: true, storm: storm.to_h }
                        else
                          log.warn("[cognitive_weather] intensify: storm #{storm_id} not found")
                          { success: false, reason: :storm_not_found }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weather] action=#{__method__} intensified=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def forecast(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng      = engine || weather_engine
                forecast = eng.weather_forecast
                log.debug("[cognitive_weather] forecast: condition=#{forecast[:condition]} " \
                          "avg_intensity=#{forecast[:avg_intensity]&.round(3)} " \
                          "storms=#{forecast[:active_storms]}")
                reply = forecast.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weather] action=#{__method__} condition=#{forecast[:condition]} storms=#{forecast[:active_storms]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def list_fronts(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng = engine || weather_engine
                fronts = eng.fronts.map(&:to_h)
                log.debug("[cognitive_weather] list_fronts: count=#{fronts.size}")
                reply = { success: true, fronts: fronts, count: fronts.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weather] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def weather_status(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng    = engine || weather_engine
                report = eng.atmospheric_report
                log.debug("[cognitive_weather] weather_status: fronts=#{report[:front_count]} " \
                          "storms=#{report[:storm_count]}")
                reply = report.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weather] action=#{__method__} fronts=#{report[:front_count]} storms=#{report[:storm_count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              private

              def weather_engine
                @weather_engine ||= Legion::Extensions::Agentic::Homeostasis::Weather::Helpers::WeatherEngine.new
              end
            end
          end
        end
      end
    end
  end
end
