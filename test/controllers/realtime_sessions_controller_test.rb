require "test_helper"

class RealtimeSessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    ActionController::Base.cache_store.clear
    @original = Openai::RealtimeClientSecret.method(:call)
    Openai::RealtimeClientSecret.define_singleton_method(:call) { { ephemeral_key: "key" } }
  end

  teardown { Openai::RealtimeClientSecret.define_singleton_method(:call, @original) }

  test "limits the conversations of each user" do
    sign_in users(:one)
    20.times { post realtime_sessions_path, as: :json }
    assert_response :created

    post realtime_sessions_path, as: :json
    assert_response :too_many_requests
    assert_match(/Too many conversations/, response.parsed_body["error"])

    sign_in users(:two)
    post realtime_sessions_path, as: :json
    assert_response :created
  end
end
