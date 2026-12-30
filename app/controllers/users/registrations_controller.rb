module Users
  class RegistrationsController < Devise::RegistrationsController
    # Keeps the invitation code from being guessed.
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      redirect_to new_user_registration_path, alert: "Too many attempts. Try again in a few minutes."
    }
    before_action :check_signup_code, only: :create

    helper_method :signup_code_required?

    private

    def signup_code_required?
      Rails.configuration.x.signup.code_required
    end

    def check_signup_code
      return if !signup_code_required? || valid_signup_code?

      build_resource(sign_up_params)
      resource.errors.add(:base, "Invitation code is not valid")
      clean_up_passwords(resource)
      set_minimum_password_length
      render :new, status: :unprocessable_content
    end

    def valid_signup_code?
      code = Rails.configuration.x.signup.code
      code.present? && ActiveSupport::SecurityUtils.secure_compare(params[:signup_code].to_s.strip, code)
    end
  end
end
