module ApplicationHelper
  # Pages that keep the floating voice button from md up. On phones it is always
  # docked in the tab bar.
  def voice_fab_on_desktop?
    controller_name == "voice" || (controller_name == "recipes" && action_name.in?(%w[index show]))
  end

  def body_classes
    return "" unless user_signed_in?

    class_names("has-tab-bar", "has-voice-fab": voice_fab_on_desktop?)
  end

  def recipes_index_filter_class(current, value)
    base = "recipes-index-filter"
    active = current == value ? " #{base}--active" : ""
    "#{base}#{active}"
  end
end
