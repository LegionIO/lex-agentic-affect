# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Motivation
          module Runners
            module Motivation
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def update_motivation(tick_results: {}, **)
                extract_drive_signals(tick_results)
                motivation_store.drive_state.decay_all
                burnout = motivation_store.burnout_check
                mode    = motivation_store.drive_state.current_mode

                if tick_results.any?
                  log.debug do
                    "action=update_motivation mode=#{mode} burnout=#{burnout[:burnout]} " \
                      "overall=#{motivation_store.drive_state.overall_level.round(3)}"
                  end
                end
                {
                  mode:              mode,
                  overall_level:     motivation_store.drive_state.overall_level.round(4),
                  intrinsic_average: motivation_store.drive_state.intrinsic_average.round(4),
                  extrinsic_average: motivation_store.drive_state.extrinsic_average.round(4),
                  amotivated:        motivation_store.drive_state.amotivated?,
                  burnout:           burnout[:burnout]
                }
              end

              def signal_drive(drive:, signal:, **)
                drive_sym = drive.to_sym
                unless Legion::Extensions::Agentic::Affect::Motivation::Helpers::Constants::DRIVE_TYPES.include?(drive_sym)
                  log.warn { 'action=signal_drive status=skipped reason=unknown_drive' }
                  return { success: false, error: "unknown drive: #{drive}" }
                end

                motivation_store.drive_state.update_drive(drive_sym, signal.to_f)
                level = motivation_store.drive_state.drive_level(drive_sym)

                log.debug { "action=signal_drive drive=#{drive_sym} level=#{level.round(3)}" }
                { success: true, drive: drive_sym, level: level.round(4) }
              end

              def commit_to_goal(goal_id:, drives:, **)
                drive_syms = Array(drives).map(&:to_sym)
                result = motivation_store.commit_goal(goal_id, drive_syms)

                if result
                  energy = motivation_store.goal_energy(goal_id)
                  log.info { "action=commit_to_goal energy=#{energy.round(3)}" }
                  { success: true, goal_id: goal_id, energy: energy.round(4) }
                else
                  log.warn { 'action=commit_to_goal status=skipped reason=no_valid_drives' }
                  { success: false, error: 'no valid drives provided' }
                end
              end

              def release_goal(goal_id:, **)
                pending = motivation_store.goal_motivations.key?(goal_id)
                motivation_store.release_goal(goal_id)
                if pending
                  log.info { "action=release_goal remaining=#{motivation_store.goal_motivations.size}" }
                else
                  log.debug { 'action=release_goal status=skipped reason=not_committed' }
                end
                { success: true, goal_id: goal_id }
              end

              def motivation_for(goal_id:, **)
                energy = motivation_store.goal_energy(goal_id)
                log.debug { "action=motivation_for energy=#{energy.round(3)}" }
                { goal_id: goal_id, energy: energy.round(4) }
              end

              def most_motivated_goal(**)
                result = motivation_store.most_motivated_goal
                log.debug { "action=most_motivated_goal found=#{!result.nil?} energy=#{result&.fetch(:energy, 0.0) || 0.0}" }
                result || { goal_id: nil, energy: 0.0, drives: [] }
              end

              def drive_status(**)
                drives = motivation_store.drive_state.drives.transform_values do |d|
                  { level: d[:level].round(4), satisfied: d[:satisfied] }
                end

                log.debug { "action=drive_status drives=#{drives.size} mode=#{motivation_store.drive_state.current_mode}" }
                {
                  drives:  drives,
                  mode:    motivation_store.drive_state.current_mode,
                  overall: motivation_store.drive_state.overall_level.round(4)
                }
              end

              def motivation_stats(**)
                stats = motivation_store.stats
                log.debug { "action=motivation_stats goals=#{stats[:goal_count]} mode=#{stats[:current_mode]}" }
                stats
              end

              private

              def motivation_store
                @motivation_store ||= Legion::Extensions::Agentic::Affect::Motivation::Helpers::MotivationStore.new
              end

              def extract_drive_signals(tick_results)
                extract_autonomy_signal(tick_results)
                extract_competence_signal(tick_results)
                extract_relatedness_signal(tick_results)
                extract_novelty_signal(tick_results)
                extract_obligation_signal(tick_results)
                extract_survival_signal(tick_results)
              end

              def extract_autonomy_signal(tick_results)
                consent_tier = tick_results.dig(:consent, :tier)
                return unless consent_tier

                signal = case consent_tier
                         when :autonomous then 1.0
                         when :collaborate then 0.7
                         when :consult     then 0.4
                         else 0.1
                         end
                motivation_store.drive_state.update_drive(:autonomy, signal)
              end

              def extract_competence_signal(tick_results)
                accuracy = tick_results.dig(:prediction_engine, :accuracy)
                return unless accuracy

                motivation_store.drive_state.update_drive(:competence, accuracy.to_f)
              end

              def extract_relatedness_signal(tick_results)
                trust_level = tick_results.dig(:trust, :overall_level)
                return unless trust_level

                motivation_store.drive_state.update_drive(:relatedness, trust_level.to_f)
              end

              def extract_novelty_signal(tick_results)
                novel = tick_results.dig(:memory_retrieval, :novel_traces)
                return unless novel

                signal = novel.positive? ? [novel.to_f / 10.0, 1.0].min : 0.1
                motivation_store.drive_state.update_drive(:novelty, signal)
              end

              def extract_obligation_signal(tick_results)
                pending = tick_results.dig(:scheduler, :pending_tasks)
                return unless pending

                signal = pending.positive? ? [pending.to_f / 20.0, 1.0].min : 0.0
                motivation_store.drive_state.update_drive(:obligation, signal)
              end

              def extract_survival_signal(tick_results)
                # Optional dependency: lex-agentic-defense Extinction subsystem.
                # dig returns nil safely when :extinction or :level is absent; the
                # guard below ensures we skip the update rather than raise.
                extinction_level = tick_results.dig(:extinction, :level)
                return unless extinction_level

                signal = extinction_level.to_f / 4.0
                motivation_store.drive_state.update_drive(:survival, signal)
              end
            end
          end
        end
      end
    end
  end
end
