module Recipes
  class UpdateOrForkFromAgent
    Result = Struct.new(:recipe, :forked, keyword_init: true)

    def self.call(user:, input:)
      new(user:, input:).call
    end

    def initialize(user:, input:)
      @user = user
      @input = input.to_h.stringify_keys
    end

    def call
      recipe_id = @input["recipe_id"]
      raise CreateFromAgent::ValidationError.new("recipe_id is required") if recipe_id.blank?

      recipe = Recipe.includes(recipe_ingredients: :ingredient).find_by(id: recipe_id)
      raise CreateFromAgent::ValidationError.new("Recipe not found.") unless recipe

      unless recipe.is_public? || recipe.user_id == @user.id
        raise CreateFromAgent::ValidationError.new("You cannot access this recipe.")
      end

      if recipe.user_id == @user.id
        Result.new(recipe: update_owned!(recipe), forked: false)
      else
        Result.new(recipe: fork!(recipe), forked: true)
      end
    end

    private

    def update_owned!(recipe)
      attributes = CreateFromAgent.attributes_from_input(merge_with_base(recipe))

      Recipe.transaction do
        recipe.assign_attributes(attributes.except(:ingredients))
        recipe.recipe_ingredients.destroy_all
        CreateFromAgent.build_ingredients(recipe, attributes[:ingredients])
        recipe.save!
      end

      recipe
    rescue ActiveRecord::RecordInvalid => e
      details = e.record.errors.full_messages
      raise CreateFromAgent::ValidationError.new("Recipe could not be saved.", details: details)
    end

    def fork!(source)
      merged = merge_with_base(source)
      merged["is_public"] = false unless @input.key?("is_public")

      CreateFromAgent.call(user: @user, input: merged)
    end

    def merge_with_base(recipe)
      base_input_hash(recipe).merge(@input.except("recipe_id"))
    end

    def base_input_hash(recipe)
      {
        "name" => recipe.name,
        "description" => recipe.description,
        "tags" => recipe.tags,
        "steps" => Array(recipe.steps),
        "glassware" => recipe.glassware,
        "garnish" => recipe.garnish,
        "is_public" => recipe.is_public?,
        "ingredients" => recipe.recipe_ingredients.sort_by(&:position).map do |ri|
          {
            "name" => ri.ingredient.name,
            "quantity" => ri.amount.to_f,
            "unit" => ri.unit
          }
        end
      }
    end
  end
end
