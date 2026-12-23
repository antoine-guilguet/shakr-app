require "test_helper"

class RecipeNoteTest < ActiveSupport::TestCase
  setup { @note = RecipeNote.new(recipe: recipes(:one), user: users(:one), body: "  Too bitter ") }

  test "rating is optional and body is stripped" do
    assert @note.valid?
    assert_equal "Too bitter", @note.body
  end

  test "rejects blank body and out of range ratings" do
    [ 0, 6, 3.5 ].each do |rating|
      @note.rating = rating
      assert_not @note.valid?, "#{rating} should be invalid"
    end

    @note.assign_attributes(rating: 5, body: " ")
    assert_not @note.valid?
  end

  test "notes from other users go away with the recipe or its owner" do
    recipes(:one).update!(is_public: true)
    RecipeNote.create!(recipe: recipes(:one), user: users(:two), body: "Nice")

    assert_difference("RecipeNote.count", -1) { assert users(:one).destroy }
  end
end
