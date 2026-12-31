module ApplicationHelper
  def recipes_index_filter_class(current, value)
    base = "recipes-index-filter"
    active = current == value ? " #{base}--active" : ""
    "#{base}#{active}"
  end

  def remove_recipe_confirmation(recipe)
    everyone = "Elle est publique : plus personne ne la verra." if recipe.is_public?
    [ "Retirer cette recette ? Elle sera supprimée définitivement, avec ses notes.", everyone ].compact.join(" ")
  end
end
