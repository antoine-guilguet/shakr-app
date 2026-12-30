# Sign-up is invitation-only in production: each account can spend our OpenAI credit.
Rails.application.configure do
  config.x.signup.code = ENV["SIGNUP_CODE"].presence
  config.x.signup.code_required = Rails.env.production? || config.x.signup.code.present?
end
