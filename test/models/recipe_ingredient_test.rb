require "test_helper"

class RecipeIngredientTest < ActiveSupport::TestCase
  test "rejects invalid unit" do
    ri = RecipeIngredient.new(
      recipe: recipes(:one),
      ingredient: ingredients(:gin),
      amount: 1,
      unit: "gallon",
      position: 99
    )
    assert_not ri.valid?
    assert_includes ri.errors[:unit], "is not included in the list"
  end

  test "to_line drops trailing zeros but keeps real decimals" do
    line = RecipeIngredient.new(ingredient: ingredients(:gin), amount: 45, unit: "ml")
    assert_equal "45 ml Gin", line.to_line

    line.amount = 0.75
    assert_equal "0.75 ml Gin", line.to_line
  end
end
