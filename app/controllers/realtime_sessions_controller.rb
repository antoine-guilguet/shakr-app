class RealtimeSessionsController < ApplicationController
  before_action :authenticate_user!

  # Every session spends OpenAI credit.
  rate_limit to: 20, within: 1.hour, by: -> { current_user.id }, with: -> {
    render json: { error: "Too many conversations this hour. Try again later." }, status: :too_many_requests
  }

  def create
    result = Openai::RealtimeClientSecret.call
    render json: result, status: :created
  rescue Openai::RealtimeClientSecret::Error => e
    render json: { error: e.message }, status: :bad_gateway
  end
end
