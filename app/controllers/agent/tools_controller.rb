module Agent
  class ToolsController < ApplicationController
    before_action :authenticate_user!

    # The only tool that spends OpenAI credit on our side.
    rate_limit to: 20, within: 1.hour, by: -> { current_user.id }, if: -> { params[:name] == "create_ai_recipe" }, with: -> {
      render json: { error: "Too many recipes created this hour. Try again later." }, status: :too_many_requests
    }

    def create
      tool_name = params[:name].to_s
      tool = ToolRegistry.default.fetch(tool_name)

      input = request.request_parameters
      result = tool.call(user: current_user, input:)

      render json: result
    rescue KeyError
      render json: { error: "Unknown tool." }, status: :not_found
    rescue Tools::BaseTool::Error => e
      render json: { error: e.message }, status: :unprocessable_content
    rescue StandardError => e
      Rails.logger.error("[Agent::ToolsController] tool=#{params[:name]} error=#{e.class} #{e.message}")
      render json: { error: "Tool execution failed." }, status: :internal_server_error
    end
  end
end
