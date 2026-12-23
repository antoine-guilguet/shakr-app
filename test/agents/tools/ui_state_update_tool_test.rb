# frozen_string_literal: true

require "test_helper"

class UiStateUpdateToolTest < ActionDispatch::IntegrationTest
  setup { sign_in users(:one) }

  test "returns the screen with normalized details" do
    body = update_screen(
      screen: "note",
      note: { body: " Too bitter ", rating: 4 },
      ingredients: [ "2 cl Campari", " " ],
      actions: [ { label: "Yes", utterance: "Yes" }, { label: "", utterance: "Ignore me" } ]
    )

    assert_response :success
    assert_equal({
      "ok" => true,
      "screen" => "note",
      "note" => { "body" => "Too bitter", "rating" => 4 },
      "ingredients" => [ "2 cl Campari" ],
      "actions" => [ { "label" => "Yes", "utterance" => "Yes" } ]
    }, body)
  end

  test "rejects unknown screens and missing details" do
    [ {}, { screen: "dance" }, { screen: "step" }, { screen: "step", step_number: 0 }, { screen: "note" } ].each do |params|
      body = update_screen(**params)

      assert_response :unprocessable_content, params.inspect
      assert body["error"].present?
    end
  end

  private

  def update_screen(**params)
    post agent_tool_path(name: "ui_state_update"), params:, as: :json
    response.parsed_body
  end
end
