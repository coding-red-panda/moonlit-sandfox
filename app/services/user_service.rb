# frozen_string_literal: true

# The UserService is responsible for handling all the required operations related to users.
# This acts as a business-logic layer between the model and the controllers.
class UserService
  # Registers a new user using the provided email and password.
  #
  # The returned User is always present:
  # - when creation fails, it is not persisted and carries its validation errors for the view.
  # - when creation succeeds, it is persisted, holds a hashed activation token that expires after
  #   User::ACTIVATION_TOKEN_TTL, and an email with the activation link has been queued for delivery.
  def register_user(email:, password:, password_confirmation: nil)
    user = User.new(email: email, password: password, password_confirmation: password_confirmation)
    return user unless user.save

    send_activation_email(user)
    user
  end

  # Sends a fresh activation link to the user with the given email address, when that user
  # exists, has not completed registration yet and their current activation token has expired.
  # While the current token is still valid nothing happens; once it has expired a new token is
  # generated and emailed.
  #
  # Returns the User when an email was queued, nil otherwise. Callers facing the public should not
  # reveal this result, so the form cannot be used to find out which addresses have an account.
  def resend_activation_email(email)
    return nil if email.blank?

    user = User.find_by(email: email)
    return nil if user.nil? || user.registered? || !user.activation_token_expired?

    user.regenerate_activation_token!
    send_activation_email(user)
    user
  end

  # Completes the registration of the user matching the given activation token.
  # The token is removed and the registered_at timestamp is set.
  #
  # Returns the activated User, or nil when the token is unknown, already used or expired.
  def activate_user(token)
    user = User.find_for_activation(token)
    return nil if user.nil? || user.activation_token_expired?

    user.update!(activation_token_digest: nil, activation_token_expires_at: nil, registered_at: Time.current)
    user
  end

  private

  # The plain token only exists on the instance that generated it, so it is handed to the mailer explicitly.
  def send_activation_email(user)
    UserMailer.with(user: user, token: user.activation_token).activation_email.deliver_later
  end
end
