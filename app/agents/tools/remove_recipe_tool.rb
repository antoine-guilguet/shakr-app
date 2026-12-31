module Tools
  class RemoveRecipeTool < BaseTool
    ASK_FIRST = "Nothing is removed yet. Ask the user if they are sure, naming the recipe and saying that it is " \
      "permanent. Call remove_recipe again with confirmed: true only after a clear yes in a later message."

    def name = "remove_recipe"

    def description
      "Permanently delete one of the user's own recipes, with its notes. " \
        "First call it without confirmed: it removes nothing and shows the recipe. Then ask the user, and call it " \
        "again with confirmed: true once they said yes. " \
        "Use recipe_id from a recent recipes_search, get_recipe, save_recipe or update_recipe result."
    end

    def parameters_schema
      {
        type: "object",
        additionalProperties: false,
        properties: {
          recipe_id: {
            type: "integer",
            description: "Database id of the recipe to remove."
          },
          confirmed: {
            type: "boolean",
            description: "Leave out on the first call. Set it to true only after the user said yes to your question."
          }
        },
        required: [ "recipe_id" ]
      }
    end

    def call(user:, input:)
      recipe = Recipe.visible_to(user).find_by(id: input["recipe_id"])
      return { ok: false, error: "Recipe not found." } unless recipe
      return { ok: false, error: "This recipe belongs to someone else, so the user cannot remove it." } if recipe.user_id != user.id
      return ask_first(recipe) unless input["confirmed"] == true

      recipe.destroy!
      { ok: true, removed: { id: recipe.id, name: recipe.name }, next: confirm_first("the recipe is removed") }
    end

    private

    def ask_first(recipe)
      warning = " Also tell them that it is public, so everyone loses it." if recipe.is_public?

      { ok: false, needs_confirmation: true, recipe: recipe_card_payload(recipe), next: "#{ASK_FIRST}#{warning}" }
    end
  end
end
