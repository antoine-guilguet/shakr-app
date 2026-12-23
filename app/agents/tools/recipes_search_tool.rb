module Tools
  class RecipesSearchTool < BaseTool
    VISIBILITIES = %w[any public private].freeze

    def name = "recipes_search"

    def description
      "Search the Shakr recipes database among recipes the user is allowed to see. " \
        "Returns the best match in full, with the user's own notes, plus a short list of other_matches. " \
        "Open one of those with get_recipe."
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

      best, *others = Recipes::Search.call(
        relation: recipes_for(user:, visibility: input["visibility"].to_s.strip.downcase),
        query: Recipes::QueryNormalizer.call(query)
      )
      return { found: false } unless best

      {
        found: true,
        recipe: recipe_with_notes_payload(best, user:),
        other_matches: others.map { |recipe| recipe_summary(recipe) }
      }
    end

    private

    def recipe_summary(recipe)
      { id: recipe.id, name: recipe.name, description: recipe.description.to_s, tags: recipe.tags }
    end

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
