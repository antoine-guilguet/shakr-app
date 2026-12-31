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

  test "index, show, new and edit render" do
    [ recipes_path, recipe_path(recipes(:one)), new_recipe_path, edit_recipe_path(recipes(:one)) ].each do |path|
      get path
      assert_response :success, path
    end
  end

  test "invalid recipe re-renders the form" do
    post recipes_path, params: { recipe: { name: "Bad", recipe_ingredients_attributes: { "0" => { amount: "1", unit: "oz" } } } }
    assert_response :unprocessable_content
  end

  test "private recipe of another user is hidden, including from guests" do
    recipes(:two).update!(is_public: false)
    get recipe_path(recipes(:two))
    assert_redirected_to root_path

    sign_out @user
    get recipe_path(recipes(:two))
    assert_redirected_to root_path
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

  test "only the owner sees the remove button, which asks for confirmation" do
    recipes(:one).update!(is_public: true)

    get recipe_path(recipes(:one))
    assert_select "form[data-turbo-confirm*='publique'] button:not(.hidden)", "Retirer"

    sign_in users(:two)
    get recipe_path(recipes(:one))
    assert_response :success
    assert_select "button", text: "Retirer", count: 0
  end

  test "user cannot destroy another users recipe" do
    recipe = recipes(:two)

    assert_no_difference("Recipe.count") do
      delete recipe_path(recipe)
    end

    assert_redirected_to recipes_path
  end
end
