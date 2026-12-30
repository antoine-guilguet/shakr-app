class RecipeGenerator
  class Error < StandardError; end

  SYSTEM_PROMPT = <<~PROMPT.freeze
    You are an expert cocktail bartender and recipe developer.
    The user will describe what they are in the mood for, their constraints, and preferences.

    Respond with a single JSON object with this exact shape (TypeScript):
    type Recipe = {
      name: string;
      description?: string;
      tags: string[];
      ingredients: {
        name: string;
        quantity: number;
        unit: "ml" | "cl" | "oz" | "dash" | "piece" | "tsp";
      }[];
      steps: string[];
      glassware?: string;
      garnish?: string;
    };

    IMPORTANT RULES:
    - Your entire response MUST be valid JSON.
    - Do NOT wrap JSON in backticks or any other formatting.
    - Do NOT include comments in the JSON.
    - Always return a single top-level object with a `recipe` key whose value is a Recipe.
    - Use only these units for ingredients: "ml", "cl", "oz", "dash", "piece", "tsp".
    - Prefer metric units ("ml" or "cl") unless the user explicitly asks for something else.
    - Provide 3–8 ingredients and 3–8 steps.
    - Write every value in English, even if the request is in another language ("citron vert" becomes "lime juice").
      Keep brand names and the established names of classic cocktails as they are.
    - Name the cocktail after its flavors or its style, never after a person who asked for it.
    - Tags should be short descriptors like "sour", "citrus", "gin", "tropical".
  PROMPT

  def self.call(prompt:)
    new(prompt:).call
  end

  def initialize(prompt:)
    @prompt = prompt.to_s.strip
  end

  def call
    raise Error, "Please describe what you're in the mood for." if @prompt.blank?

    chat_response = perform_request
    payload = parse_response(chat_response)
    normalize_recipe(payload)
  rescue Error
    raise
  rescue StandardError => e
    Rails.logger.error(
      "[RecipeGenerator] Unexpected error: #{e.class} - #{e.message}\n#{e.backtrace&.first(5)&.join("\n")}"
    )
    raise Error, "Sorry, something went wrong while generating your recipe."
  end

  private

  def perform_request
    ensure_openai_configured!

    client = OpenAI::Client.new(request_timeout: 25)
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    response = client.chat(
      parameters: {
        model: Rails.configuration.x.openai.model,
        response_format: { type: "json_object" },
        messages: [
          { role: "system", content: SYSTEM_PROMPT },
          { role: "user", content: "Create a cocktail recipe based on this request:\n\n#{@prompt}" }
        ]
      }
    )
    duration_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round

    Rails.logger.info(
      "[RecipeGenerator] OpenAI request completed duration_ms=#{duration_ms}"
    )

    response
  rescue Faraday::Error => e
    body = e.response&.dig(:body)
    body = body.to_json if body.is_a?(Hash)
    Rails.logger.error(
      "[RecipeGenerator] OpenAI error: #{e.class} body=#{body.to_s.slice(0, 500)}"
    )
    raise Error, "The AI service is unavailable right now. Please try again in a moment."
  end

  def ensure_openai_configured!
    return if ENV["OPENAI_API_KEY"].present?

    Rails.logger.error("[RecipeGenerator] OPENAI_API_KEY is not set")
    raise Error, "AI is not configured yet. Please contact support."
  end

  def parse_response(chat_response)
    content = chat_response.dig("choices", 0, "message", "content")

    unless content
      snippet = chat_response.to_json.slice(0, 500)
      Rails.logger.error("[RecipeGenerator] Missing message content in response: #{snippet}")
      raise Error, "The AI response was incomplete. Please try again."
    end

    JSON.parse(content)
  rescue JSON::ParserError => e
    Rails.logger.error(
      "[RecipeGenerator] JSON parsing error: #{e.message} content=#{content.to_s.slice(0, 500)}"
    )
    raise Error, "The AI returned an invalid response. Please try again."
  end

  def normalize_recipe(payload)
    recipe = payload["recipe"] || payload
    raise Error, "The AI did not return a recipe." unless recipe.is_a?(Hash)

    ingredients = Array(recipe["ingredients"]).filter_map do |ingredient|
      next unless ingredient.is_a?(Hash)

      name = ingredient["name"].to_s.strip
      quantity = ingredient["quantity"].to_f
      unit = ingredient["unit"].to_s.strip

      next if name.blank? || quantity <= 0

      unit = unit.downcase
      unit = "ml" unless RecipeIngredient::UNITS.include?(unit)

      {
        name:,
        quantity:,
        unit:
      }
    end

    {
      name: recipe["name"].to_s.presence || "Untitled Cocktail",
      description: recipe["description"].to_s.presence,
      tags: Array(recipe["tags"]).map { |t| t.to_s.strip }.reject(&:blank?),
      ingredients:,
      steps: Array(recipe["steps"]).map { |s| s.to_s.strip }.reject(&:blank?),
      glassware: recipe["glassware"].to_s.presence,
      garnish: recipe["garnish"].to_s.presence
    }
  end
end
