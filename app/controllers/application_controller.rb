class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  before_action :configure_permitted_parameters, if: :devise_controller?
  helper_method :mobile_device?

  protected

  def configure_permitted_parameters
    added_attrs = %i[first_name last_name username]
    devise_parameter_sanitizer.permit(:sign_up, keys: added_attrs)
    devise_parameter_sanitizer.permit(:account_update, keys: added_attrs)
  end

  def after_sign_in_path_for(resource_or_scope)
    stored_location_for(resource_or_scope) || root_path
  end

  def after_sign_up_path_for(_resource_or_scope)
    root_path
  end

  def after_sign_out_path_for(_resource_or_scope)
    root_path
  end

  def mobile_device?
    user_agent = request.user_agent.to_s
    user_agent.match?(/Android|iPhone|iPad|iPod|IEMobile|Opera Mini/i)
  end
end
