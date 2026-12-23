require "test_helper"

class RecipeNotesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @recipe = recipes(:one)
    @recipe.update!(is_public: true)
    @mine = RecipeNote.create!(recipe: @recipe, user: users(:one), body: "Mine only", rating: 4)
    @theirs = RecipeNote.create!(recipe: @recipe, user: users(:two), body: "Someone else")
  end

  test "notes tab only shows the current user's notes" do
    sign_in users(:one)
    get recipe_path(@recipe, tab: "notes")

    assert_response :success
    assert_select ".recipe-note", 1
    assert_select ".recipe-note-body", "Mine only"
    assert_select ".recipe-tab[aria-current=page]", "Your notes (1)"
  end

  test "guests see the recipe without notes" do
    get recipe_path(@recipe, tab: "notes")

    assert_response :success
    assert_select ".recipe-tab", 0
    assert_select ".recipe-note", 0
    assert_select ".ai-recipe-ingredients"
  end

  test "deletes own note but never another user's" do
    sign_in users(:one)

    assert_no_difference("RecipeNote.count") { delete recipe_note_path(@recipe, @theirs) }
    assert_difference("RecipeNote.count", -1) { delete recipe_note_path(@recipe, @mine) }
    assert_redirected_to recipe_path(@recipe, tab: "notes")
  end
end
