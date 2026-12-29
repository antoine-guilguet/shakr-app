require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "destroying a user also destroys their recipes" do
    user = users(:one)
    assert user.recipes.any?

    assert user.destroy
    assert_empty Recipe.where(user_id: user.id)
  end
end
