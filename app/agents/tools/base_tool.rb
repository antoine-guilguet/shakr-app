module Tools
  class BaseTool
    class Error < StandardError; end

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

    # Full recipe payload rendered by the voice UI card.
    def recipe_card_payload(recipe)
      {
        id: recipe.id,
        name: recipe.name,
        is_public: recipe.is_public?,
        description: recipe.description.to_s,
        tags: recipe.tags,
        url: recipe_url_path(recipe),
        ingredients: recipe.recipe_ingredients.map(&:to_line),
        steps_preview: recipe.steps.map { |step| step.to_s.strip }.reject(&:blank?)
      }
    end

    def recipe_url_path(recipe)
      Rails.application.routes.url_helpers.recipe_path(recipe)
    end
  end
end
