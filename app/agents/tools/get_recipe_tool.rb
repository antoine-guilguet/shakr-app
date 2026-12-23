module Tools
  class GetRecipeTool < BaseTool
    def name = "get_recipe"

    def description
      "Read one recipe by id, with full ingredients, steps and the user's own notes. " \
        "Use it to open one of the other_matches from recipes_search, or to re-read a recipe."
    end

    def parameters_schema
      {
        type: "object",
        additionalProperties: false,
        properties: {
          recipe_id: {
            type: "integer",
            description: "Database id of the recipe to read."
          }
        },
        required: [ "recipe_id" ]
      }
    end

    def call(user:, input:)
      recipe = Recipe.visible_to(user).find_by(id: input["recipe_id"])
      return { found: false } unless recipe

      { found: true, recipe: recipe_with_notes_payload(recipe, user:) }
    end
  end
end
