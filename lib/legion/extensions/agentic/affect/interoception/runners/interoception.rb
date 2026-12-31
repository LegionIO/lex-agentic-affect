# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Interoception
          module Runners
            module Interoception
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def report_vital(channel:, value:, **)
                smoothed = body_budget.report_vital(channel: channel, value: value.to_f)
                unless smoothed
                  log.warn { 'action=report_vital status=skipped reason=invalid_channel' }
                  return { success: false, error: :invalid_channel, valid_channels: Legion::Extensions::Agentic::Affect::Interoception::Helpers::Constants::VITAL_CHANNELS }
                end

                deviation = body_budget.deviation_for(channel)
                log.debug do
                  "action=report_vital channel=#{channel} smoothed=#{smoothed.round(3)} " \
                    "deviation=#{deviation.round(3)}"
                end
                {
                  success:   true,
                  channel:   channel,
                  smoothed:  smoothed.round(4),
                  deviation: deviation.round(4),
                  label:     body_budget.vital_label(channel)
                }
              end

              def create_somatic_marker(action:, domain:, valence:, strength: 1.0, **)
                marker = body_budget.create_marker(action: action, domain: domain, valence: valence.to_f, strength: strength.to_f)
                log.debug { "action=create_somatic_marker valence=#{marker.valence.round(3)} label=#{marker.label}" }
                { success: true, marker: marker.to_h }
              end

              def query_bias(action:, domain: nil, **)
                bias = body_budget.bias_for_action(action: action, domain: domain)
                label = if bias > Legion::Extensions::Agentic::Affect::Interoception::Helpers::Constants::MARKER_POSITIVE_THRESHOLD * Legion::Extensions::Agentic::Affect::Interoception::Helpers::Constants::MARKER_INFLUENCE
                          :approach
                        elsif bias < Legion::Extensions::Agentic::Affect::Interoception::Helpers::Constants::MARKER_NEGATIVE_THRESHOLD * Legion::Extensions::Agentic::Affect::Interoception::Helpers::Constants::MARKER_INFLUENCE
                          :avoid
                        else
                          :neutral
                        end
                log.debug { "action=query_bias bias=#{bias.round(3)} label=#{label}" }
                { success: true, action: action, domain: domain, bias: bias.round(4), label: label }
              end

              def reinforce_somatic(action:, domain: nil, amount: 0.1, **)
                markers = body_budget.reinforce_markers(action: action, domain: domain, amount: amount.to_f)
                log.debug { "action=reinforce_somatic matches=#{markers.size}" }
                { success: true, action: action, domain: domain }
              end

              def deviating_vitals(**)
                deviations = body_budget.deviating_channels
                log.debug { "action=deviating_vitals count=#{deviations.size}" }
                { success: true, deviations: deviations, count: deviations.size }
              end

              def body_status(**)
                health = body_budget.overall_health
                label = body_budget.body_budget_label
                log.debug { "action=body_status health=#{health.round(3)} label=#{label}" }
                {
                  success:  true,
                  health:   health.round(4),
                  label:    label,
                  channels: body_budget.channel_count,
                  markers:  body_budget.marker_count
                }
              end

              def update_interoception(**)
                before = body_budget.marker_count
                body_budget.decay_markers
                health = body_budget.overall_health
                if before.positive?
                  log.debug do
                    "action=update_interoception before=#{before} remaining=#{body_budget.marker_count} " \
                      "health=#{health.round(3)}"
                  end
                end
                {
                  success:  true,
                  health:   health.round(4),
                  label:    body_budget.body_budget_label,
                  channels: body_budget.channel_count,
                  markers:  body_budget.marker_count
                }
              end

              def interoception_stats(**)
                stats = body_budget.to_h
                log.debug { "action=interoception_stats channels=#{stats[:channels]} markers=#{stats[:markers]}" }
                { success: true, stats: stats }
              end

              private

              def body_budget
                @body_budget ||= Legion::Extensions::Agentic::Affect::Interoception::Helpers::BodyBudget.new
              end
            end
          end
        end
      end
    end
  end
end
