module Tools
  # Lets the agent choose which immersive screen is displayed. Recipes themselves are never sent
  # here: the UI already receives them from the recipe tools.
  class UiStateUpdateTool < BaseTool
    SCREENS = %w[home recipe ingredients step note finish].freeze
    MAX_ACTIONS = 3

    def name = "ui_state_update"

    def description
      "Choose the screen the user sees. Call it whenever the conversation moves to another moment."
    end

    def parameters_schema
      {
        type: "object",
        additionalProperties: false,
        properties: {
          screen: {
            type: "string",
            enum: SCREENS,
            description: "Screen to display."
          },
          step_number: {
            type: "integer",
            minimum: 1,
            description: "Step being read, starting at 1. Required for the step screen."
          },
          note: {
            type: "object",
            additionalProperties: false,
            description: "Required for the note screen: the note as you understood it, before saving.",
            properties: {
              body: { type: "string" },
              rating: { type: "integer", minimum: RecipeNote::RATINGS.min, maximum: RecipeNote::RATINGS.max }
            },
            required: [ "body" ]
          },
          ingredients: {
            type: "array",
            items: { type: "string" },
            description: "Only when quantities are adjusted for this time: the full list, one line each, e.g. '2 cl Campari'."
          },
          actions: {
            type: "array",
            maxItems: MAX_ACTIONS,
            description: "Optional quick replies to your question. Leave out to use the screen's default buttons.",
            items: {
              type: "object",
              additionalProperties: false,
              properties: {
                label: { type: "string", description: "1 to 3 words." },
                utterance: { type: "string", description: "What the user says by tapping it." }
              },
              required: [ "label", "utterance" ]
            }
          }
        },
        required: [ "screen" ]
      }
    end

    def call(user:, input:)
      screen = input["screen"].to_s
      raise Error, "screen must be one of: #{SCREENS.join(', ')}" unless SCREENS.include?(screen)

      step_number = input["step_number"].to_i if input["step_number"]
      raise Error, "step_number is required for the step screen" if screen == "step" && !step_number&.positive?

      note = normalize_note(input["note"])
      raise Error, "note is required for the note screen" if screen == "note" && note.nil?

      {
        ok: true,
        screen:,
        step_number:,
        note:,
        ingredients: clean_lines(input["ingredients"]).presence,
        actions: normalize_actions(input["actions"])
      }.compact
    end

    private

    def normalize_note(note)
      return unless note.is_a?(Hash) && note["body"].present?

      rating = note["rating"].to_i
      { body: note["body"].to_s.strip, rating: (rating if RecipeNote::RATINGS.cover?(rating)) }
    end

    def normalize_actions(actions)
      Array(actions).grep(Hash).filter_map do |action|
        label, utterance = action.values_at("label", "utterance").map { |value| value.to_s.strip }
        { label:, utterance: } if label.present? && utterance.present?
      end.first(MAX_ACTIONS)
    end

    def clean_lines(lines)
      Array(lines).map { |line| line.to_s.strip }.compact_blank
    end
  end
end
