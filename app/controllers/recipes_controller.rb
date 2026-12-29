class RecipesController < ApplicationController
  before_action :authenticate_user!, except: %i[ show ]

  before_action :set_recipe_for_show, only: %i[ show ]
  before_action :set_recipe_for_owner, only: %i[ edit update destroy ]
  before_action :redirect_mobile_form_access_to_voice, only: %i[ new edit ]

  def index
    @visibility_filter = params[:visibility].presence_in(%w[public private]) || "all"

    scope = case @visibility_filter
    when "public" then Recipe.published
    when "private" then current_user.recipes
    else Recipe.visible_to(current_user)
    end

    @recipes = scope.order(updated_at: :desc)
  end

  def new
    @recipe = Recipe.new
    @recipe.recipe_ingredients.build
  end

  def create
    @recipe = current_user.recipes.new(recipe_params)

    if @recipe.save
      redirect_to @recipe, notice: "Recipe created successfully."
    else
      ensure_recipe_ingredient_rows
      render :new, status: :unprocessable_content
    end
  end

  def show
    return unless user_signed_in?

    @notes = @recipe.recipe_notes.where(user: current_user).newest_first.to_a
    @tab = params[:tab] == "notes" ? "notes" : "recipe"
  end

  def edit
    ensure_recipe_ingredient_rows
  end

  def update
    if @recipe.update(recipe_params)
      redirect_to @recipe, notice: "Recipe updated successfully."
    else
      ensure_recipe_ingredient_rows
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @recipe.destroy
    redirect_to recipes_path, notice: "Recipe deleted successfully."
  end

  private

  def set_recipe_for_show
    @recipe = Recipe.visible_to(current_user)
      .includes(recipe_ingredients: :ingredient)
      .find_by(id: params[:id])
    return if @recipe

    redirect_to root_path, alert: "Recipe not found."
  end

  def set_recipe_for_owner
    @recipe = current_user.recipes.find_by(id: params[:id])
    return if @recipe

    redirect_to recipes_path, alert: "Recipe not found."
  end

  def ensure_recipe_ingredient_rows
    return if @recipe.recipe_ingredients.reject(&:marked_for_destruction?).any?

    @recipe.recipe_ingredients.build
  end

  def recipe_params
    permitted = params.require(:recipe).permit(
      :name,
      :description,
      :glassware,
      :garnish,
      :tags,
      :steps,
      :is_public,
      recipe_ingredients_attributes: [
        :id,
        :ingredient_id,
        :amount,
        :unit,
        :position,
        :_destroy
      ]
    )

    attrs = {
      name: permitted[:name],
      description: permitted[:description],
      glassware: permitted[:glassware],
      garnish: permitted[:garnish],
      tags: parse_tags(permitted[:tags]),
      steps: parse_steps(permitted[:steps]),
      recipe_ingredients_attributes: permitted[:recipe_ingredients_attributes]
    }
    attrs[:is_public] = permitted[:is_public] if permitted.key?(:is_public)
    attrs
  end

  def parse_tags(tags_string)
    return [] if tags_string.blank?

    tags_string
      .split(",")
      .map(&:strip)
      .reject(&:blank?)
  end

  def parse_steps(steps_string)
    return [] if steps_string.blank?

    steps_string
      .lines
      .map(&:strip)
      .reject(&:blank?)
  end

  def redirect_mobile_form_access_to_voice
    return unless mobile_device?

    redirect_to voice_path, notice: "On mobile, create and edit recipes with the voice assistant."
  end
end
