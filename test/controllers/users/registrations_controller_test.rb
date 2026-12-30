require "test_helper"

class Users::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    ActionController::Base.cache_store.clear
    @signup = Rails.configuration.x.signup
    @original = [ @signup.code, @signup.code_required ]
    @signup.code = "negroni"
    @signup.code_required = true
  end

  teardown { @signup.code, @signup.code_required = @original }

  test "signs up with the invitation code" do
    assert_difference("User.count", 1) { sign_up(code: " negroni ") }
    assert_redirected_to root_path
  end

  test "refuses a wrong or missing code and keeps what was typed" do
    [ "spritz", nil ].each do |code|
      assert_no_difference("User.count") { sign_up(code:) }
      assert_response :unprocessable_content
      assert_select "#error_explanation", /Invitation code is not valid/
      assert_select "input[name='user[email]'][value='new@example.com']"
    end
  end

  test "sign-up is closed when a code is required but none is configured" do
    @signup.code = nil

    assert_no_difference("User.count") { sign_up(code: "") }
    assert_response :unprocessable_content
  end

  test "sign-up is open and shows no code field when no code is required" do
    @signup.code_required = false

    get new_user_registration_path
    assert_select "input[name=signup_code]", false
    assert_difference("User.count", 1) { sign_up(code: nil) }
  end

  test "stops repeated guesses" do
    10.times { sign_up(code: "spritz") }

    assert_no_difference("User.count") { sign_up(code: "negroni") }
    assert_redirected_to new_user_registration_path
  end

  private

  def sign_up(code:)
    post user_registration_path, params: {
      signup_code: code,
      user: { first_name: "New", last_name: "User", email: "new@example.com", password: "password123" }
    }
  end
end
