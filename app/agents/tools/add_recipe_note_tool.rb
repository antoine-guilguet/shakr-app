module Tools
  class AddRecipeNoteTool < BaseTool
    def name = "add_recipe_note"

    def description
      "Save the user's private note or feedback on an existing recipe they can see. " \
        "Only call it once you have read the note back and the user said yes to it in a later message. " \
        "Use recipe_id from a recent recipes_search, get_recipe, save_recipe or update_recipe result."
    end

    def parameters_schema
      {
        type: "object",
        additionalProperties: false,
        properties: {
          recipe_id: {
            type: "integer",
            description: "Database id of the recipe the note is about."
          },
          body: {
            type: "string",
            description: "The note, in the user's own words and language."
          },
          rating: {
            type: "integer",
            minimum: RecipeNote::RATINGS.min,
            maximum: RecipeNote::RATINGS.max,
            description: "Optional rating out of 5. Only set it when the user gives one."
          }
        },
        required: [ "recipe_id", "body" ]
      }
    end

    def call(user:, input:)
      recipe = Recipe.visible_to(user).find_by(id: input["recipe_id"])
      return { ok: false, error: "Recipe not found." } unless recipe

      note = user.recipe_notes.new(recipe:, body: input["body"], rating: input["rating"])
      return { ok: false, error: "Note could not be saved.", details: note.errors.full_messages } unless note.save

      {
        ok: true,
        note: { id: note.id, body: note.body, rating: note.rating },
        recipe: { id: recipe.id, name: recipe.name, url: recipe_url_path(recipe) },
        next: confirm_first("the note is saved")
      }
    end
  end
end
