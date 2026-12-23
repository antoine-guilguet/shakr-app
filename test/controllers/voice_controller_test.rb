require "test_helper"

class VoiceControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in @user
  end

  test "show returns success" do
    get voice_path
    assert_response :success
    assert_match(/data-voice-agent-autostart-value="false"/, response.body)
  end

  test "show with autostart sets autostart data attribute" do
    get voice_path(autostart: 1)
    assert_response :success
    assert_match(/data-voice-agent-autostart-value="true"/, response.body)
  end

  test "show requires authentication" do
    sign_out @user
    get voice_path
    assert_redirected_to new_user_session_path
  end

  test "root shows the agent when signed in and the marketing page otherwise" do
    get root_path
    assert_select "[data-controller=voice-agent]"

    sign_out @user
    get root_path
    assert_select ".homepage-hero"
  end

  test "recipe pages show the microphone to signed-in users only" do
    recipe = recipes(:one)
    recipe.update!(is_public: true)

    get recipes_path
    assert_select "[data-controller=voice-dock]"
    get recipe_path(recipe)
    assert_select "[data-controller=voice-dock][data-voice-dock-recipe-id-value='#{recipe.id}']"

    sign_out @user
    get recipes_path
    assert_select "[data-controller=voice-dock]", false
  end

  test "signing in leads to the agent" do
    sign_out @user
    @user.update!(password: "a-test-password")
    post user_session_path, params: { user: { email: @user.email, password: "a-test-password" } }
    assert_redirected_to root_path
  end
end
