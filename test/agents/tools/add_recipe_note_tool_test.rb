# frozen_string_literal: true

require "test_helper"

class AddRecipeNoteToolTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in @user
  end

  test "saves a note on another user's public recipe without changing it" do
    recipe = recipes(:two)
    recipe.update!(is_public: true)

    assert_no_changes -> { recipe.reload.updated_at } do
      add_note(recipe_id: recipe.id, body: "Too bitter", rating: 4)
    end

    assert_equal true, response.parsed_body["ok"]
    note = @user.recipe_notes.sole
    assert_equal [ recipe, "Too bitter", 4 ], [ note.recipe, note.body, note.rating ]
  end

  test "refuses another user's private recipe" do
    recipes(:two).update!(is_public: false)

    assert_no_difference("RecipeNote.count") { add_note(recipe_id: recipes(:two).id, body: "Hi") }
    assert_equal "Recipe not found.", response.parsed_body["error"]
  end

  test "returns details when the note is invalid" do
    assert_no_difference("RecipeNote.count") { add_note(recipe_id: recipes(:one).id, body: "", rating: 9) }
    assert_equal false, response.parsed_body["ok"]
    assert_equal 2, response.parsed_body["details"].size
  end

  test "is exposed to the agent" do
    assert_includes ToolRegistry.default.definitions_for_openai.pluck(:name), "add_recipe_note"
  end

  private

  def add_note(params)
    post agent_tool_path(name: "add_recipe_note"), params:, as: :json
    assert_response :success
  end
end
