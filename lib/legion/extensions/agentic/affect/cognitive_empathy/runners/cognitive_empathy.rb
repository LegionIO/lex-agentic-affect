# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module CognitiveEmpathy
          module Runners
            module CognitiveEmpathy
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if defined?(Legion::Extensions::Helpers::Lex)

              def process_human_observations(human_observations: [], **)
                return { processed: 0 } if human_observations.empty?

                human_observations.each do |obs|
                  identity  = obs[:identity].to_s
                  bond_role = obs[:bond_role] || :unknown

                  take_empathic_perspective(
                    agent_id:         identity,
                    perspective_type: :affective,
                    predicted_state:  { bond_role: bond_role, channel: obs[:channel] },
                    confidence:       bond_role == :partner ? 0.7 : 0.4
                  )

                  virulence = bond_role == :partner ? 0.3 : 0.05
                  engine.emotional_contagion(emotion_valence: 0.5, intensity: virulence)
                end

                log.debug { "action=process_human_observations count=#{human_observations.size}" }
                { processed: human_observations.size }
              end

              def take_empathic_perspective(agent_id:, perspective_type:, predicted_state:, confidence: 0.5, **)
                perspective = engine.take_perspective(
                  agent_id:         agent_id,
                  perspective_type: perspective_type,
                  predicted_state:  predicted_state,
                  confidence:       confidence
                )
                unless perspective
                  log.warn { 'action=take_empathic_perspective status=skipped reason=limit_or_invalid_type' }
                  return { success: false, reason: :limit_or_invalid_type }
                end

                log.debug { 'action=take_empathic_perspective status=recorded' }
                { success: true, perspective_id: perspective.id, agent_id: agent_id,
                  perspective_type: perspective_type }
              end

              def record_empathic_outcome(perspective_id:, actual_state:, **)
                perspective = engine.record_outcome(perspective_id: perspective_id, actual_state: actual_state)
                unless perspective
                  log.debug { 'action=record_empathic_outcome status=skipped reason=not_found' }
                  return { success: false, reason: :not_found }
                end

                log.info do
                  "action=record_empathic_outcome accuracy=#{perspective.accuracy.round(4)} " \
                    "accurate=#{perspective.accurate?}"
                end
                { success: true, perspective_id: perspective_id,
                  accuracy: perspective.accuracy.round(4), accurate: perspective.accurate? }
              end

              def empathic_accuracy_for(agent_id:, **)
                accuracy = engine.empathic_accuracy(agent_id: agent_id)
                label = accuracy_label(accuracy)
                log.debug { "action=empathic_accuracy_for accuracy=#{accuracy.round(4)} label=#{label}" }
                { success: true, agent_id: agent_id, accuracy: accuracy.round(4), label: label }
              end

              def overall_empathic_accuracy(**)
                accuracy = engine.overall_accuracy
                label = accuracy_label(accuracy)
                log.debug { "action=overall_empathic_accuracy accuracy=#{accuracy.round(4)} label=#{label}" }
                { success: true, accuracy: accuracy.round(4), label: label }
              end

              def apply_emotional_contagion(emotion_valence:, intensity:, **)
                level = engine.emotional_contagion(emotion_valence: emotion_valence, intensity: intensity)
                log.debug { "action=apply_emotional_contagion level=#{level.round(4)} state=#{engine.empathic_state}" }
                { success: true, contagion_level: level.round(4), empathic_state: engine.empathic_state }
              end

              def current_empathic_state(**)
                log.debug do
                  "action=current_empathic_state state=#{engine.empathic_state} " \
                    "level=#{engine.contagion_level.round(4)}"
                end
                { success: true, empathic_state: engine.empathic_state,
                  contagion_level: engine.contagion_level.round(4) }
              end

              def perspectives_for_agent(agent_id:, **)
                list = engine.perspectives_for(agent_id: agent_id).map(&:to_h)
                log.debug { "action=perspectives_for_agent count=#{list.size}" }
                { success: true, agent_id: agent_id, perspectives: list, count: list.size }
              end

              def empathic_blind_spots(**)
                least = engine.least_accurate_agent
                most  = engine.most_accurate_agent
                log.debug { "action=empathic_blind_spots has_comparison=#{!least.nil? && !most.nil?}" }
                { success: true, least_accurate_agent: least, most_accurate_agent: most,
                  overall_accuracy: engine.overall_accuracy.round(4) }
              end

              def update_cognitive_empathy(**)
                engine.tick
                state = engine.to_h
                if state[:perspective_count].positive? || !state[:contagion_level].zero?
                  log.debug do
                    "action=update_cognitive_empathy perspectives=#{state[:perspective_count]} " \
                      "state=#{state[:empathic_state]}"
                  end
                end
                { success: true }.merge(state)
              end

              def cognitive_empathy_stats(**)
                stats = engine.to_h
                log.debug do
                  "action=cognitive_empathy_stats perspectives=#{stats[:perspective_count]} " \
                    "resolved=#{stats[:resolved_count]}"
                end
                { success: true }.merge(stats)
              end

              private

              def engine
                @engine ||= Legion::Extensions::Agentic::Affect::CognitiveEmpathy::Helpers::EmpathyEngine.new
              end

              def accuracy_label(accuracy)
                Legion::Extensions::Agentic::Affect::CognitiveEmpathy::Helpers::Constants::ACCURACY_LABELS.each do |range, lbl|
                  return lbl if range.cover?(accuracy) # rubocop:disable Legion/Extension/RunnerReturnHash
                end
                :blind
              end
            end
          end
        end
      end
    end
  end
end
