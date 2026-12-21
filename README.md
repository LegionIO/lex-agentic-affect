# lex-agentic-affect

Domain consolidation gem for emotion, affect, and motivational processing. Bundles 17 source extensions into one loadable unit under `Legion::Extensions::Agentic::Affect`.

## Overview

**Gem**: `lex-agentic-affect`
**Version**: 0.1.15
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

| Actor | Interval | What It Does |
|-------|----------|--------------|
| `Emotion::Actor::MomentumDecay` | Every 60s | Decays emotional momentum |
| `Empathy::Actor::DecayModels` | Every 300s | Decays stale mental models in empathy store |
| `Fatigue::Actor::UpdateFatigue` | Every 60s | Advances fatigue accumulation and recovery |
| `Flow::Actor::UpdateFlow` | Every 30s | Updates flow state detection |
| `Interoception::Actor::Decay` | Every 60s | Decays interoceptive body state signals |
| `Mood::Actor::UpdateMood` | Every 60s | Updates mood baseline |
| `Reappraisal::Actor::AutoRegulate` | Every 300s | Processes pending emotional events |
| `Regulation::Actor::RegulateEmotion` | Every 60s | Runs skill decay maintenance (background only — not live regulation) |
| `Resilience::Actor::UpdateResilience` | Every 120s | Updates resilience and recovery metrics |
| `SomaticMarker::Actor::Decay` | Every 30s | Decays somatic marker strength |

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

If settings cannot be read, inference is unavailable, or a provider returns
an unusable result, the runner keeps the supplied appraisal or uses the
automatic local strategy. An I/O failure reading settings skips the model call
and reports the original exception once through `handle_exception`. The next
event reads settings again. Invalid settings and programming errors propagate.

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

## Emotion scoring

GAIA calls `evaluate_valence` and `gut_instinct` during a tick. Each call reads
one snapshot under `extensions.agentic.affect.emotion` before updating the
baseline or momentum. Partial settings keep the defaults for omitted fields.
Scores and thresholds must be finite numbers from 0 to 1. Each group of
weights must sum to 1. Windows and saturation counts are positive integers.

| Key | Default |
|---|---|
| `valence.deadline_window_seconds` | `86400` |
| `valence.familiarity_saturation` | `100` signals in one domain |
| `valence.unknown_source_urgency` | `0.1` |
| `valence.source_urgency` | `firmware_violation` 1, `human_direct` 0.9, `direct_address` 0.8, `mesh_priority` 0.7, `scheduled` 0.4, `partner_absence` 0.2, `ambient` 0.1 |
| `valence.signal_defaults` | `urgency_hint` 0, `domain_weight` 0.5, `impact_scope` 0.3, `reversibility` 0.5, `outcome_severity` 0.3, `novelty_score` 0.5 |
| `valence.urgency_weights` | `deadline` 0.5, `source` 0.3, `hint` 0.2 |
| `valence.importance_weights` | `domain` 0.3, `impact` 0.2, `irreversibility` 0.25, `severity` 0.25 |
| `gut.memory_saturation` | `10` memory signals |
| `gut.confidence_weights` | `consensus` 0.6, `evidence` 0.4 |
| `gut.confidence_threshold` | `0.5`, unless the caller passes a threshold |
| `gut.thresholds` | `alarm_urgency` 0.7, `alarm_importance` 0.7, `heightened_arousal` 0.7, `explore_novelty` 0.7, `explore_familiarity` 0.3, `attend_importance` 0.6, `calm_arousal` 0.2 |

The caller's source type selects the urgency score. `evaluate_partner_absence`
also uses `valence.source_urgency.partner_absence`. The source map accepts
only the listed keys and has no effect on caller identity or permissions.
Keep `calm_arousal` below `heightened_arousal`. Signal classification still
checks for an alarm first. A lower memory saturation makes each observation
contribute more evidence until the evidence score reaches 1.

## Notes

- `Affect::Motivation` reads the optional `:extinction` level from `tick_results` to update the survival drive.
- `Regulation::Actor::RegulateEmotion` calls `update_emotional_regulation` (skill decay), not `regulate_emotion` which requires a live emotion signal and cannot be safely called as a background tick.

## Development

```bash
bundle install
mkdir -p tmp
bundle exec rubocop -A
bundle exec rspec --format json --out tmp/rspec_results.json --format progress --out tmp/rspec_progress.txt
```

## License

MIT
