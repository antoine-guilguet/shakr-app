require "test_helper"

class RecipesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in @user
  end

  test "create recipe with nested ingredients" do
    assert_difference("Recipe.count", 1) do
      assert_no_difference("Ingredient.count") do
        post recipes_path, params: {
          recipe: {
            name: "Paper Plane",
            description: "",
            glassware: "",
            garnish: "",
            tags: "citrus",
            steps: "Shake\nStrain",
            recipe_ingredients_attributes: {
              "0" => {
                ingredient_id: ingredients(:gin).id,
                amount: "0.75",
                unit: "oz"
              }
            }
          }
        }
      end
    end

    assert_redirected_to recipe_path(Recipe.order(:created_at).last)
    follow_redirect!
    assert_response :success
  end

  test "phones can reach the create and edit forms" do
    headers = { "User-Agent" => "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)" }

    get recipes_path, headers: headers
    assert_select "a[href=?]", new_recipe_path

    get recipe_path(recipes(:one)), headers: headers
    assert_select "a[href=?]", edit_recipe_path(recipes(:one))

    [ new_recipe_path, edit_recipe_path(recipes(:one)) ].each do |path|
      get path, headers: headers

      assert_response :success
      assert_select "form.recipe-form"
    end
  end

  test "owner can destroy own recipe" do
    recipe = recipes(:one)

    assert_difference("Recipe.count", -1) do
      delete recipe_path(recipe)
    end

    assert_redirected_to recipes_path
  end

  test "user cannot destroy another users recipe" do
    recipe = recipes(:two)

    assert_no_difference("Recipe.count") do
      delete recipe_path(recipe)
    end

    assert_redirected_to recipes_path
  end

  test "signed in pages render the phone tab bar and a single voice button" do
    [ recipes_path, recipe_path(recipes(:one)), voice_path, edit_user_registration_path ].each do |path|
      get path

      assert_response :success
      assert_select "nav.tab-bar a", 2
      assert_select ".voice-agent-fab", 1
    end
  end

  test "signed out pages have no tab bar" do
    sign_out @user
    get root_path

    assert_response :success
    assert_select "nav.tab-bar", 0
    assert_select ".voice-agent-fab", 0
  end

  test "flash messages are driven by the flash controller" do
    delete recipe_path(recipes(:one))
    follow_redirect!

    assert_select ".flash[data-controller='flash']", text: "Recipe deleted successfully."
  end
end
