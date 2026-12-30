module Tools
  class UpdateRecipeTool < BaseTool
    def name = "update_recipe"

    def description
      "Update an existing recipe the user can see. If the recipe belongs to the user, it is updated in place. " \
        "If it is a public recipe owned by someone else, a new private copy is created in the user's collection. " \
        "Always send complete ingredients and steps arrays (same shape as save_recipe). " \
        "Use recipe_id from a recent recipes_search result, or call recipes_search again first."
    end

    def parameters_schema
      {
        type: "object",
        additionalProperties: false,
        properties: {
          recipe_id: {
            type: "integer",
            description: "Database id of the recipe to update (from recipes_search)."
          },
          **SaveRecipeTool::RECIPE_PROPERTIES.deep_merge(
            ingredients: { description: "Full list of ingredients for the recipe." },
            is_public: {
              description: "Leave out to keep the current visibility (a new copy is private). Set it to true only after " \
                "the user said yes to: everyone will see it, are you sure? Set it to false when they want it private."
            }
          )
        },
        required: [ "recipe_id", "name", "ingredients", "steps" ]
      }
    end

    def call(user:, input:)
      result = Recipes::UpdateOrForkFromAgent.call(user: user, input: input)

      {
        ok: true,
        forked: result.forked,
        recipe: recipe_card_payload(result.recipe),
        next: confirm_first(
          "#{result.forked ? "their own copy" : "the change"} is saved (the recipe is #{visibility_of(result.recipe)})"
        )
      }
    rescue Recipes::CreateFromAgent::ValidationError => e
      {
        ok: false,
        error: e.message,
        details: e.details
      }
    end
  end
end
