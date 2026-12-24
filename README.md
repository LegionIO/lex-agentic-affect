# lex-agentic-affect

Domain consolidation gem for emotion, affect, and motivational processing. Bundles 17 source extensions into one loadable unit under `Legion::Extensions::Agentic::Affect`.

## Overview

**Gem**: `lex-agentic-affect`
**Version**: 0.1.18
**Namespace**: `Legion::Extensions::Agentic::Affect`

## Sub-Modules

| Sub-Module | Source Gem | Purpose |
|---|---|---|
| `Affect::Emotion` | `lex-emotion` | Four-dimensional emotional valence/arousal, EMA momentum, gut instinct |
| `Affect::Mood` | `lex-mood` | Background mood baseline distinct from discrete emotions |
| `Affect::Appraisal` | `lex-appraisal` | Lazarus appraisal theory — primary/secondary appraisal of events |
| `Affect::CognitiveEmpathy` | `lex-cognitive-empathy` | Cognitive empathy processing |
| `Affect::Empathy` | `lex-empathy` | Affective and cognitive empathy |
| `Affect::Reappraisal` | `lex-cognitive-reappraisal` | Gross process model — six emotion regulation strategies |
| `Affect::Regulation` | `lex-emotional-regulation` | Regulation strategy selection and effectiveness tracking |
| `Affect::Defusion` | `lex-cognitive-defusion` | ACT-style cognitive defusion from difficult thoughts |
| `Affect::Contagion` | `lex-cognitive-contagion` | Emotional contagion spread across agent interactions |
| `Affect::SomaticMarker` | `lex-somatic-marker` | Damasio somatic marker hypothesis — gut-feeling tagging |
| `Affect::Interoception` | `lex-interoception` | Internal body state signals (fatigue, tension, arousal) |
| `Affect::Flow` | `lex-flow` | Csikszentmihalyi flow state |
| `Affect::Fatigue` | `lex-fatigue` | Mental fatigue accumulation and recovery modeling |
| `Affect::Motivation` | `lex-motivation` | Drive states — homeostatic and intrinsic motivation |
| `Affect::Reward` | `lex-reward` | Reward signal computation and prediction error |
| `Affect::Resilience` | `lex-resilience` | Recovery capacity and stress inoculation |
| `Affect::Resonance` | `lex-cognitive-resonance` | Affective resonance patterns |

## Actors

The table lists default intervals. Under `extensions.agentic.affect`, configure
`interval_seconds` for `emotion.momentum`, `empathy`, `fatigue`, `flow`,
`interoception`, `mood`, `reappraisal`, `regulation`, `resilience` and
`somatic_marker`. The host reads positive whole seconds at timer startup.

| Actor | Interval | What It Does |
|-------|----------|--------------|
| `Emotion::Actor::MomentumDecay` | Every 60s | Decays emotional momentum |
| `Empathy::Actor::DecayModels` | Every 300s | Decays stale mental models in empathy store |
| `Fatigue::Actor::UpdateFatigue` | Every 60s | Applies measured load or continues explicit rest |
| `Flow::Actor::UpdateFlow` | Every 30s | Evaluates measured work or a reported interruption |
| `Interoception::Actor::Decay` | Every 60s | Decays interoceptive body state signals |
| `Mood::Actor::UpdateMood` | Every 60s | Updates mood from valid timing or emotional measurements |
| `Reappraisal::Actor::AutoRegulate` | Every 300s | Processes pending emotional events |
| `Regulation::Actor::RegulateEmotion` | Every 60s | Runs skill decay maintenance (background only — not live regulation) |
| `Resilience::Actor::UpdateResilience` | Every 120s | Updates resilience and recovery metrics |
| `SomaticMarker::Actor::Decay` | Every 30s | Decays somatic marker strength |

Fatigue, Flow, Mood and Resilience run through the native LegionIO runner
without task generation or relationship checks. Callers supply measurements
in `tick_results:`. A scheduled call with no measurements returns the current
state with `status: :skipped` and leaves history alone. Explicit rest and
recovery from an active adversity continue on the timer. The host can report
the runner invocation as completed even when the measurement was skipped.

## Installation

```ruby
gem 'lex-agentic-affect'
```

## Usage

Emotion, Motivation, Reward, Reappraisal and Resonance clients work without a
LegionIO daemon. Load the other clients and actors through the LegionIO host.

```ruby
require 'legion/extensions/agentic/affect'

# Signal a drive
motivation = Legion::Extensions::Agentic::Affect::Motivation::Client.new
motivation.signal_drive(drive: :novelty, signal: 0.8)
motivation.commit_to_goal(goal_id: 'explore_codebase', drives: [:novelty, :competence])

# Check motivation state
motivation.drive_status[:drives][:novelty]
# => { level: 0.53, satisfied: false }
```

## Initiative and feedback

```ruby
require 'legion/extensions/agentic/affect/helpers/initiative_drive'

Legion::Extensions::Agentic::Affect::Helpers::InitiativeDrive.call(
  reports: [], uncertainty: 1.0, inferred: true
)
# => { clarification_bonus: 0.05, reason: :early_imprint, reports: 0, prediction_error: 0.0 }
```

Self supplies one topic's human benefit reports after checking their attribution.
Affect reads the most recent 200 rows by default, ignores replayed, generated and
internal reports, and counts each valid report ID once. It rebuilds the reward
model on every call, so reading the same history twice gives the same score.
An uncertain early inference or unexpected rejection can give a clarification
up to 5% extra weight. The score grants no permissions. Set a lower bonus cap
to reduce this influence or set it to zero to keep measuring prediction error
without changing priorities.

## Reappraisal

When the host starts `legion-llm`, Affect uses its structured output helper.
It sends the event and initial appraisal as data under the `gaia:mind` service
identity. The service profile retains authorization, audit and metering while
skipping GAIA advisory review. Affect also disables debate for this request.
The separate gut check can still examine routing statistics. The request asks
the provider to select no tools. The host can still attach built-in definitions.

If model settings cannot be read, inference is unavailable, or a provider
returns an unusable result, the runner keeps the supplied appraisal or uses
the automatic local strategy. An I/O failure reading the model settings skips
inference and reports the original exception once through `handle_exception`.
The next event reads settings again. The local engine needs its own event
limits and scoring settings to operate. Invalid values and programming errors
propagate.

Configure these keys under `extensions.agentic.affect`. Affect registers its
defaults with `legion-settings` when loaded. Partial profiles, reloads and
thread-local overlays use the same defaults, including for standalone callers.

| Key | Default | Effect |
|---|---|---|
| `initiative_drive.report_limit` | `200` | Read between 1 and 200 recent reports. |
| `initiative_drive.success_signal` | `1.0` | Weight a confirmed benefit with a positive number up to 1. |
| `initiative_drive.failure_signal` | `-1.0` | Weight a confirmed miss with a negative number no lower than −1. |
| `initiative_drive.max_clarification_bonus` | `0.05` | Limit both sources of extra weight to a value from 0 to 0.05. The cap rounds down to six decimal places. |
| `reappraisal.llm_enabled` | `true` | Set to `false` to keep reappraisal local. |
| `reappraisal.max_tokens` | `256` | Set a positive integer output budget. |
| `reappraisal.max_events`, `max_reappraisals` | `300`, `500` | Keep a positive event capacity. Set log capacity to zero to keep no log. |
| `reappraisal.most_regulated_limit`, `report_limit` | `5`, `3` | Choose how many events the query and summary show. |
| `reappraisal.negative_valence_threshold`, `high_intensity_threshold` | `-0.3`, `0.7` | Determine whether an event is negative or intense. |
| `reappraisal.highly_negative_threshold` | `-0.6` | Select the local response for a strongly negative event. |
| `reappraisal.difficulty_multiplier`, `intensity_reduction` | `0.5`, `0.5` | Scale the effect on intense events and the reduction in intensity. |
| `reappraisal.strategy_effectiveness` | `reinterpretation` 0.25, `distancing` 0.15, `benefit_finding` 0.20, `normalizing` 0.12, `perspective_taking` 0.18, `temporal_distancing` 0.10 | Adjust the valence shift per strategy. |

## Reward, motivation and resonance

These sections also live under `extensions.agentic.affect`. The reward
history limit controls stored observations. The distinct initiative report
limit bounds how many human reports can influence a single decision. No
profile can replay more than 200 reports or grant a bonus above 0.05.

| Key | Default | Effect |
|---|---|---|
| `reward.source_weights` | `prediction_accuracy` 0.20, `curiosity_resolved` 0.15, `goal_achieved` 0.20, `social_approval` 0.10, `flow_state` 0.10, `error_avoidance` 0.10, `novelty_encounter` 0.10, `homeostatic_balance` 0.05 | Use nonnegative weights totaling at most 1. Set a weight to zero to silence a source. |
| `reward.average_alpha`, `prediction_alpha`, `learning_threshold` | `0.15`, `0.1`, `0.05` | Control averaging, prediction and the minimum error for learning. |
| `reward.history_limit`, `domain_history_limit`, `recent_limit` | `200`, `50`, `20` | Set global and per-domain retention and the number of recent rewards returned. Each allows zero. |
| `reward.temporal_discount`, `momentum_window`, `trend_minimum`, `trend_threshold` | `0.95`, `10`, `5`, `0.05` | Set the discount factor, observation window, minimum sample count and change required for a trend. |
| `reward.volatility_minimum` | `3` | Require this many samples before reporting volatility. |
| `reward.error_cutoffs` | `large_positive` 0.3, `positive` 0.1, `neutral` −0.05, `negative` −0.3 | Select the first matching lower bound in descending order. Smaller errors are classified as `large_negative`. |
| `reward.anhedonia_threshold`, `euphoria_threshold` | `-0.3`, `0.7` | Mark unusually low and high average rewards. |
| `motivation.initial_level`, `drive_alpha`, `decay_rate`, `satisfaction_threshold` | `0.5`, `0.1`, `0.02`, `0.6` | Choose initial drive strength, adaptation, per-tick decay and satisfaction. |
| `motivation.approach_threshold`, `avoidance_threshold`, `burnout_threshold`, `amotivation_threshold` | `0.6`, `0.3`, `0.15`, `0.2` | Keep the first three thresholds in descending order. The last checks every drive. |
| `motivation.burnout_ticks`, `max_goals` | `10`, `50` | Set the number of low ticks before burnout and the number of tracked goals. Both must be positive. |
| `resonance.vigilance`, `learning_rate`, `max_categories` | `0.7`, `0.2`, `200` | Set match sensitivity, prototype updates and retention. Explicit vigilance or manual adjustments take precedence. Zero capacity disables retention. |

## Emotion scoring

GAIA calls `evaluate_valence` and `gut_instinct` during a tick. Each call reads
one snapshot under `extensions.agentic.affect.emotion` before updating the
baseline or momentum. Partial settings keep the defaults for omitted fields.
Scores and thresholds must be finite numbers from 0 to 1. Each group of
weights must sum to 1. Windows and saturation counts are positive integers.

| Key | Default |
|---|---|
| `baseline` | `initial_mean` 0.5, `initial_stddev` 0.25, `minimum_stddev` 0.1 (positive), `alpha` 0.05 |
| `momentum` | `alpha` 0.3, `history_limit` 100 (zero disables retention) |
| `attention` | `weights` of 0.4 for urgency, 0.35 for importance and 0.25 for novelty, `multiplier` 0.3 |
| `partner_absence` | `base_importance` 0.4, `importance_scale` 0.1, `max_importance` 0.7, `novelty` 0.1, `familiarity` 0.8 |
| `knowledge_vulnerability` | `urgency_boost` 0.3, `critical_multiplier` 1.5, `domain_weight` 0.6, `impact_scope` 0.5, `novelty_score` 0.3 |
| `valence.deadline_window_seconds` | `86400` |
| `valence.familiarity_saturation` | `100` signals in one domain |
| `valence.unknown_source_urgency` | `0.1` |
| `valence.source_urgency` | `firmware_violation` 1, `human_direct` 0.9, `direct_address` 0.8, `mesh_priority` 0.7, `scheduled` 0.4, `partner_absence` 0.2, `ambient` 0.1 |
| `valence.signal_defaults` | `urgency_hint` 0, `domain_weight` 0.5, `impact_scope` 0.3, `reversibility` 0.5, `outcome_severity` 0.3, `novelty_score` 0.5 |
| `valence.urgency_weights` | `deadline` 0.5, `source` 0.3, `hint` 0.2 |
| `valence.importance_weights` | `domain` 0.3, `impact` 0.2, `irreversibility` 0.25, `severity` 0.25 |
| `gut.min_support` | `2` independent supporting events, integer at least 2 |
| `gut.memory_saturation` | `10` independent supporting events |
| `gut.confidence_weights` | `consensus` 0.6, `evidence` 0.4 |
| `gut.confidence_threshold` | `0.5`, unless the caller passes a threshold |
| `gut.thresholds` | `alarm_urgency` 0.7, `alarm_importance` 0.7, `heightened_arousal` 0.7, `explore_novelty` 0.7, `explore_familiarity` 0.3, `attend_importance` 0.6, `calm_arousal` 0.2 |

The caller's source type selects the urgency score. `evaluate_partner_absence`
also uses `valence.source_urgency.partner_absence`. The source map accepts
only the listed keys and has no effect on caller identity or permissions.
Keep `calm_arousal` below `heightened_arousal`. Signal classification still
checks for an alarm first. A lower memory saturation makes each observation
contribute more evidence until the evidence score reaches 1.

Pass the number of **prior** accepted events in the current owner's project
and domain through `domain_count:`. The runner divides this count by
`valence.familiarity_saturation` and caps the result at 1. An explicit zero
starts a new history. Supplying a count keeps the calculation independent of
the receiver's baseline. A standalone client can omit the argument to maintain
its own domain counters and moving baseline.

```ruby
client = Legion::Extensions::Agentic::Affect::Emotion::Client.new
result = client.evaluate_valence(signal: {}, domain: 'review', domain_count: 12)
outcomes = [
  { event_id: 'check-a', direction: :support },
  { event_id: 'check-b', direction: :support }
]
client.gut_instinct(valences: [result[:valence]], memory_signals: outcomes)
```

The caller must select verified outcomes for the same owner, project and
decision. Each row contains an opaque event ID and a direction of `:support`
or `:contradict`. Repeated copies count once. Conflicting copies of the same
event and untyped entries contribute nothing. A valence alone describes a
signal and cannot establish agreement. The caller must check `:reliable`
before using a signal to decide an action.

The example gives familiarity 0.12 and confidence 0.68 under the defaults.
A third independent event in the opposite direction cuts that confidence to
about 0.227. The score multiplies the weighted consensus and evidence score
by the positive margin of supporting over contrary events divided by the total.
Below the support minimum, confidence is zero even when the threshold is zero.

## Notes

- `Affect::Motivation` reads the optional `:extinction` level from `tick_results` to update the survival drive.
- `Regulation::Actor::RegulateEmotion` calls `update_emotional_regulation` (skill decay), not `regulate_emotion` which requires a live emotion signal and cannot be safely called as a background tick.

## Reading the logs

At debug level, `action=evaluate_valence` identifies scoped scoring and reports the four dimensions. `action=gut_instinct` reports independent support and contradiction counts, the confidence threshold and whether the resulting signal was reliable. `action=initiative_drive` shows how many human outcomes were accepted and why the clarification bonus changed. The records omit the original observations and event identifiers.

Empty maintenance ticks are quiet. A nonempty batch with no usable measurement reports a skip reason. Info events record changes such as entering rest or committing a goal. When optional reappraisal is enabled, the native logs distinguish provider availability, invalid output and an accepted result without copying the prompt or reply.

## Development

```bash
bundle install
mkdir -p tmp
bundle exec rubocop -A
bundle exec rspec --format json --out tmp/rspec_results.json --format progress --out tmp/rspec_progress.txt
```

## License

MIT
