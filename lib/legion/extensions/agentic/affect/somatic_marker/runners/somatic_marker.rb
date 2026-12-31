# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module SomaticMarker
          module Runners
            module SomaticMarker
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def register_marker(action:, domain:, valence:, source: :experience, **)
                marker = store.register_marker(action: action, domain: domain, valence: valence, source: source)
                log.debug { "action=register_marker valence=#{marker.valence.round(3)}" }
                { success: true, marker: marker.to_h }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :register_marker)
                { success: false, error: e.message }
              end

              def evaluate_option(action:, domain:, **)
                result = store.evaluate_option(action: action, domain: domain)
                log.debug do
                  "action=evaluate_option signal=#{result[:signal]} valence=#{result[:valence].round(3)} " \
                    "matches=#{result[:marker_count]}"
                end
                { success: true }.merge(result)
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :evaluate_option)
                { success: false, error: e.message }
              end

              def make_decision(options:, domain:, **)
                result = store.decide(options: options, domain: domain)
                log.debug { "action=make_decision options=#{options.size} ranked=#{result[:ranked].size}" }
                { success: true, decision: result }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :make_decision)
                { success: false, error: e.message }
              end

              def reinforce(marker_id:, outcome_valence:, **)
                marker = store.reinforce_marker(marker_id: marker_id, outcome_valence: outcome_valence)
                unless marker
                  log.debug { 'action=reinforce status=skipped reason=marker_not_found' }
                  return { success: false, error: 'marker not found' }
                end

                log.debug { "action=reinforce valence=#{marker.valence.round(3)}" }
                { success: true, marker: marker.to_h }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :reinforce)
                { success: false, error: e.message }
              end

              def update_body(arousal: nil, tension: nil, comfort: nil, gut_signal: nil, **)
                state = store.update_body_state(
                  arousal:    arousal,
                  tension:    tension,
                  comfort:    comfort,
                  gut_signal: gut_signal
                )
                log.debug { "action=update_body composite=#{state.composite_valence.round(3)} stressed=#{state.stressed?}" }
                { success: true, body_state: state.to_h }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :update_body)
                { success: false, error: e.message }
              end

              def body_state(**)
                state = store.body_state
                log.debug { "action=body_state composite=#{state.composite_valence.round(3)}" }
                { success: true, body_state: state.to_h }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :body_state)
                { success: false, error: e.message }
              end

              def markers_for_action(action:, domain:, **)
                markers = store.markers_for(action: action, domain: domain)
                log.debug { "action=markers_for_action count=#{markers.size}" }
                { success: true, markers: markers.map(&:to_h), count: markers.size }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :markers_for_action)
                { success: false, error: e.message }
              end

              def recent_decisions(limit: 10, **)
                decisions = store.decision_history(limit: limit)
                log.debug { "action=recent_decisions count=#{decisions.size}" }
                { success: true, decisions: decisions, count: decisions.size }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :recent_decisions)
                { success: false, error: e.message }
              end

              def update_somatic_markers(**)
                result = store.decay_all
                if result[:markers_removed].positive? || result[:markers_decayed].positive?
                  log.debug do
                    "action=update_somatic_markers remaining=#{result[:markers_decayed]} " \
                      "removed=#{result[:markers_removed]}"
                  end
                end
                { success: true }.merge(result)
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :update_somatic_markers)
                { success: false, error: e.message }
              end

              def somatic_marker_stats(**)
                stats = store.to_h
                log.debug { "action=somatic_marker_stats markers=#{stats[:marker_count]} decisions=#{stats[:decision_count]}" }
                { success: true }.merge(stats)
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :somatic_marker_stats)
                { success: false, error: e.message }
              end

              private

              def store
                @store ||= Legion::Extensions::Agentic::Affect::SomaticMarker::Helpers::MarkerStore.new
              end
            end
          end
        end
      end
    end
  end
end
