require "test_helper"

class RemoveRecipeToolTest < ActionDispatch::IntegrationTest
  setup do
    @recipe = recipes(:one)
    sign_in users(:one)
  end

  test "asks for confirmation and removes nothing on the first call" do
    assert_no_difference("Recipe.count") { remove(@recipe) }

    body = response.parsed_body
    assert_equal false, body["ok"]
    assert_equal true, body["needs_confirmation"]
    assert_equal @recipe.name, body.dig("recipe", "name")
    assert_not_includes body["next"], "public"
  end

  test "only a real true counts as confirmation" do
    assert_no_difference("Recipe.count") { remove(@recipe, confirmed: "false") }
  end

  test "warns when the recipe is public" do
    @recipe.update!(is_public: true)
    remove(@recipe)

    assert_includes response.parsed_body["next"], "everyone loses it"
  end

  test "removes the recipe and its notes once confirmed" do
    RecipeNote.create!(recipe: @recipe, user: users(:one), body: "Too sweet")

    assert_difference([ "Recipe.count", "RecipeNote.count" ], -1) { remove(@recipe, confirmed: true) }
    assert_equal true, response.parsed_body["ok"]
    assert_equal @recipe.id, response.parsed_body.dig("removed", "id")
  end

  test "never removes someone else's recipe" do
    recipes(:two).update!(is_public: true)
    assert_no_difference("Recipe.count") { remove(recipes(:two), confirmed: true) }
    assert_match(/someone else/, response.parsed_body["error"])

    recipes(:two).update!(is_public: false)
    assert_no_difference("Recipe.count") { remove(recipes(:two), confirmed: true) }
    assert_equal "Recipe not found.", response.parsed_body["error"]
  end

  test "is offered to the agent" do
    assert_includes ToolRegistry.default.definitions_for_openai.pluck(:name), "remove_recipe"
  end

  private

  def remove(recipe, **options)
    post agent_tool_path(name: "remove_recipe"), params: { recipe_id: recipe.id, **options }, as: :json
    assert_response :success
  end
end
