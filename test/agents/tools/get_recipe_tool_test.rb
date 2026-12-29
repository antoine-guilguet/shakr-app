# frozen_string_literal: true

require "test_helper"

class GetRecipeToolTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @recipe = recipes(:two)
    @recipe.update!(is_public: true)
    sign_in @user
  end

  test "returns the full recipe with only the user's own latest notes" do
    6.times { |i| RecipeNote.create!(recipe: @recipe, user: @user, body: "Note #{i}", rating: 4) }
    RecipeNote.create!(recipe: @recipe, user: users(:two), body: "Not yours")

    body = get_recipe(@recipe.id)

    assert_equal true, body["found"]
    assert_equal @recipe.id, body.dig("recipe", "id")
    assert_kind_of Array, body.dig("recipe", "ingredients")
    assert_equal [ "Note 5", "Note 4", "Note 3", "Note 2", "Note 1" ], body.dig("recipe", "your_notes").pluck("body")
  end

  test "does not reveal another user's private recipe" do
    @recipe.update!(is_public: false)
    assert_equal({ "found" => false }, get_recipe(@recipe.id))
  end

  test "search returns the best match with notes and other matches as summaries" do
    best = Recipe.create!(user: @user, name: "Zombie", steps: [ "Blend" ])
    other = Recipe.create!(user: users(:two), name: "Tiki Bowl", description: "A zombie cousin", is_public: true)
    hidden = Recipe.create!(user: users(:two), name: "Secret Zombie")
    RecipeNote.create!(recipe: best, user: @user, body: "Less rum")

    post agent_tool_path(name: "recipes_search"), params: { query: "zombie" }, as: :json
    body = response.parsed_body

    assert_equal "Zombie", body.dig("recipe", "name")
    assert_equal "Less rum", body.dig("recipe", "your_notes", 0, "body")
    assert_equal [ other.id ], body["other_matches"].pluck("id")
    assert_not_includes body["other_matches"].pluck("id"), hidden.id
  end

  private

  def get_recipe(id)
    post agent_tool_path(name: "get_recipe"), params: { recipe_id: id }, as: :json
    assert_response :success
    response.parsed_body
  end
end
