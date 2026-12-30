module Tools
  class BaseTool
    class Error < StandardError; end

    NOTES_LIMIT = 5

    def name
      raise NotImplementedError
    end

    def description
      raise NotImplementedError
    end

    # JSON schema (OpenAI function calling compatible)
    def parameters_schema
      raise NotImplementedError
    end

    def call(user:, input:)
      raise NotImplementedError
    end

    def definition_for_openai
      {
        type: "function",
        name:,
        description:,
        parameters: parameters_schema
      }
    end

    private

    # Read by the model right before it answers: it forgets to confirm when only its instructions say so.
    def confirm_first(what)
      "Start your next reply by telling the user that #{what}, in a few words. Then continue."
    end

    def visibility_of(recipe)
      recipe.is_public? ? "public, visible to everyone" : "private"
    end

    # Full recipe payload rendered by the voice UI card.
    def recipe_card_payload(recipe)
      {
        id: recipe.id,
        name: recipe.name,
        is_public: recipe.is_public?,
        description: recipe.description.to_s,
        tags: recipe.tags,
        url: recipe_url_path(recipe),
        ingredients: recipe.recipe_ingredients.includes(:ingredient).map(&:to_line),
        steps_preview: recipe.steps.map { |step| step.to_s.strip }.reject(&:blank?)
      }
    end

    # Same payload plus the user's own latest notes, for tools that read a recipe.
    def recipe_with_notes_payload(recipe, user:)
      notes = recipe.recipe_notes.where(user:).newest_first.limit(NOTES_LIMIT)

      recipe_card_payload(recipe).merge(
        your_notes: notes.map { |note| { body: note.body, rating: note.rating, date: note.created_at.to_date.iso8601 } }
      )
    end

    def recipe_url_path(recipe)
      Rails.application.routes.url_helpers.recipe_path(recipe)
    end
  end
end
