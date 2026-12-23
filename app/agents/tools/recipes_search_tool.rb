module Tools
  class RecipesSearchTool < BaseTool
    VISIBILITIES = %w[any public private].freeze

    def name = "recipes_search"

    def description
      "Search the Shakr recipes database and return one best matching recipe the user is allowed to see."
    end

    def parameters_schema
      {
        type: "object",
        additionalProperties: false,
        properties: {
          query: {
            type: "string",
            description: "What the user is looking for, e.g. 'margarita', 'negroni', 'tropical rum'."
          },
          visibility: {
            type: "string",
            enum: VISIBILITIES,
            description: "Optional filter. 'private' means the user's own recipes. 'public' means community recipes."
          }
        },
        required: [ "query" ]
      }
    end

    def call(user:, input:)
      query = input.fetch("query", "").to_s.strip
      raise Error, "query is required" if query.blank?

      recipe = Recipes::Search.call(
        relation: recipes_for(user:, visibility: input["visibility"].to_s.strip.downcase),
        query: Recipes::QueryNormalizer.call(query)
      )
      return { found: false } unless recipe

      { found: true, recipe: recipe_card_payload(recipe) }
    end

    private

    # Unknown or missing visibility falls back to everything the user can see.
    def recipes_for(user:, visibility:)
      case visibility
      when "public" then Recipe.published
      when "private" then user.recipes
      else Recipe.visible_to(user)
      end
    end
  end
end
