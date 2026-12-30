# frozen_string_literal: true

require "test_helper"

class Openai::RealtimeClientSecretTest < ActiveSupport::TestCase
  FakeClient = Struct.new(:captured_parameters) do
    def json_post(path:, parameters:)
      self.captured_parameters = parameters
      {
        "value" => "ephemeral_test_key",
        "expires_at" => Time.current.iso8601
      }
    end
  end

  test "includes ui_state_update in realtime tools" do
    tool_names = captured_session[:tools].map { |tool| tool[:name] }

    assert_includes tool_names, "ui_state_update"
    assert_includes tool_names, "update_recipe"
  end

  test "speaks and transcribes French" do
    session = captured_session

    assert_equal({ model: "gpt-transcribe", languages: [ "fr" ] }, session.dig(:audio, :input, :transcription))
    assert_includes session[:instructions], "Always speak French"
  end

  test "names the language the way an older transcription model expects" do
    original_model = ENV["OPENAI_TRANSCRIBE_MODEL"]
    ENV["OPENAI_TRANSCRIBE_MODEL"] = "whisper-1"

    assert_equal({ model: "whisper-1", language: "fr" }, captured_session.dig(:audio, :input, :transcription))
  ensure
    ENV["OPENAI_TRANSCRIBE_MODEL"] = original_model
  end

  test "leaves answers to the browser, so noise cannot trigger them" do
    turn_detection = captured_session.dig(:audio, :input, :turn_detection)

    assert_equal false, turn_detection[:create_response]
  end

  private

  # The session settings sent to OpenAI, without calling it.
  def captured_session
    original_api_key = ENV["OPENAI_API_KEY"]
    ENV["OPENAI_API_KEY"] = "test-openai-key"

    fake_client = FakeClient.new
    original_new = OpenAI::Client.method(:new)

    OpenAI::Client.define_singleton_method(:new) do |**_kwargs|
      fake_client
    end

    Openai::RealtimeClientSecret.call
    fake_client.captured_parameters[:session]
  ensure
    ENV["OPENAI_API_KEY"] = original_api_key
    OpenAI::Client.define_singleton_method(:new) do |**kwargs|
      original_new.call(**kwargs)
    end
  end
end
