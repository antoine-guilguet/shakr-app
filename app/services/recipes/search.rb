# frozen_string_literal: true

module Recipes
  # Full-text search with trigram fallback on recipe name. Returns the best matches first.
  # Expects +relation+ to already enforce visibility (public / private / any).
  class Search
    FTS_CONFIG = "simple"
    SIMILARITY_THRESHOLD = 0.25
    DEFAULT_LIMIT = 4

    INGREDIENT_JOIN_SQL = <<~SQL.squish.freeze
      LEFT JOIN (
        SELECT recipe_id, string_agg(ingredients.name, ' ') AS ingredient_text
        FROM recipe_ingredients
        INNER JOIN ingredients ON ingredients.id = recipe_ingredients.ingredient_id
        GROUP BY recipe_id
      ) ing_agg ON ing_agg.recipe_id = recipes.id
    SQL

    DOCUMENT_SQL = "(recipes.search_vector || to_tsvector('#{FTS_CONFIG}', coalesce(ing_agg.ingredient_text, '')))".freeze

    def self.call(relation:, query:, limit: DEFAULT_LIMIT)
      new(relation:, query:, limit:).call
    end

    def initialize(relation:, query:, limit: DEFAULT_LIMIT)
      # Scope by allowed ids so ranking never conflicts with the relation's own SELECT or ORDER.
      @scope = Recipe.where(id: relation.unscope(:order).select(:id)).limit(limit)
      @query = query.to_s.strip
    end

    def call
      return [] if @query.blank?

      full_text_matches.presence || similar_names
    end

    private

    def full_text_matches
      @scope
        .joins(INGREDIENT_JOIN_SQL)
        .where("#{DOCUMENT_SQL} @@ plainto_tsquery(?, ?)", FTS_CONFIG, @query)
        .order(sanitized_order("ts_rank_cd(#{DOCUMENT_SQL}, plainto_tsquery(?, ?))", FTS_CONFIG, @query))
        .to_a
    end

    def similar_names
      @scope
        .where("similarity(lower(recipes.name::text), lower(?)) > ?", @query, SIMILARITY_THRESHOLD)
        .order(sanitized_order("similarity(lower(recipes.name::text), lower(?))", @query))
        .to_a
    end

    # Best score first, then most recent. sanitize_sql_array quotes the user input.
    def sanitized_order(score_sql, *binds)
      Arel.sql(Recipe.sanitize_sql_array([ "#{score_sql} DESC, recipes.updated_at DESC, recipes.id DESC", *binds ]))
    end
  end
end
