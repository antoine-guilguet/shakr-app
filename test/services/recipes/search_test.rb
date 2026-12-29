# frozen_string_literal: true

require "test_helper"

class Recipes::SearchTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @other = users(:two)
  end

  test "ranks name match above recency when description matches" do
    Recipe.create!(
      user: @other,
      name: "Margarita",
      description: "ok",
      is_public: true,
      tags: [],
      steps: [],
      updated_at: 3.days.ago
    )
    Recipe.create!(
      user: @other,
      name: "Other Drink",
      description: "margarita style cocktail",
      is_public: true,
      tags: [],
      steps: [],
      updated_at: 1.hour.ago
    )

    rel = Recipe.where(is_public: true)
    found = Recipes::Search.call(relation: rel, query: "margarita")

    assert_equal [ "Margarita", "Other Drink" ], found.map(&:name)
  end

  test "finds recipe by ingredient name" do
    recipe = Recipe.create!(
      user: @other,
      name: "House Special",
      description: "",
      is_public: true,
      tags: [],
      steps: []
    )
    recipe.recipe_ingredients.create!(
      ingredient: ingredients(:gin),
      amount: 45,
      unit: "ml",
      position: 0
    )

    rel = Recipe.where(is_public: true)
    found = Recipes::Search.call(relation: rel, query: "gin")

    assert_includes found, recipe
  end

  test "limits results and returns an empty list when nothing matches" do
    3.times { |i| Recipe.create!(user: @other, name: "Zombie #{i}", is_public: true) }

    assert_equal 2, Recipes::Search.call(relation: Recipe.published, query: "zombie", limit: 2).size
    assert_equal [], Recipes::Search.call(relation: Recipe.published, query: "qqqqxyz")
    assert_equal [], Recipes::Search.call(relation: Recipe.published, query: " ")
  end

  test "falls back to similar names on misspelled queries" do
    recipe = Recipe.create!(user: @other, name: "Caipirinha", is_public: true)

    assert_equal [ recipe ], Recipes::Search.call(relation: Recipe.published, query: "caipirina")
  end
end
