require "test_helper"

class RecipeTest < ActiveSupport::TestCase
  test "creates recipe with ingredient from catalog via nested attributes" do
    recipe = Recipe.new(
      name: "Gin highball",
      user: users(:one),
      tags: [],
      steps: [ "stir" ],
      recipe_ingredients_attributes: {
        "0" => {
          ingredient_id: ingredients(:gin).id,
          amount: "1",
          unit: "oz"
        }
      }
    )

    assert recipe.save
    assert_equal 1, recipe.recipe_ingredients.count
    assert_equal ingredients(:gin).id, recipe.recipe_ingredients.first.ingredient_id
  end

  test "visible_to returns public recipes plus the user's own" do
    recipes(:one).update!(is_public: false)
    recipes(:two).update!(is_public: false)
    assert_equal [ recipes(:one) ], Recipe.visible_to(users(:one)).to_a
    assert_empty Recipe.visible_to(nil)

    recipes(:two).update!(is_public: true)
    assert_equal recipes(:one, :two).to_set, Recipe.visible_to(users(:one)).to_set
    assert_equal [ recipes(:two) ], Recipe.visible_to(nil).to_a
  end

  test "fixture recipe has ordered recipe ingredients" do
    r = recipes(:one)
    names = r.recipe_ingredients.map { |line| line.ingredient.name }
    assert_equal [ "Gin", "Lemon juice" ], names
  end
end
