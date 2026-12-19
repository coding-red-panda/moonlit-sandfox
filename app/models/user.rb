# frozen_string_literal: true

# The user on the website.
# This record offers the bare minimum to identify and work with a user across the application.
# Any information provided by the user will be stored in separate associations linked to the
# User model, such as a profile, characters and what not.
class User < ApplicationRecord
  # How long an activation link stays valid after it has been generated.
  ACTIVATION_TOKEN_TTL = 10.minutes

  has_secure_password # bcrypt password hashing

  # The plain activation token. Only available in memory on the instance that generated it;
  # the database stores nothing but its SHA-256 digest.
  attr_reader :activation_token

  # Callbacks
  before_create :generate_activation_token

  # Normalizations
  normalizes :email, with: ->(email) { email.strip.downcase }

  # Model Validations
  validates :email, uniqueness: true, presence: true
  validates :password, length: { minimum: 8 }, if: -> { new_record? || password.present? }

  # Returns the SHA-256 hex digest of the given activation token.
  def self.digest_activation_token(token)
    Digest::SHA256.hexdigest(token)
  end

  # Finds the user whose activation token matches the given plain token, or nil.
  def self.find_for_activation(token)
    return nil if token.blank?

    find_by(activation_token_digest: digest_activation_token(token))
  end

  # Returns true once the user has confirmed their email address.
  def registered?
    registered_at.present?
  end

  # Returns true when the activation token can no longer be used.
  def activation_token_expired?
    activation_token_expires_at.nil? || activation_token_expires_at.past?
  end

  # Replaces the activation token with a new one, invalidating any previously sent link,
  # and resets the expiry. The new plain token is available through #activation_token.
  def regenerate_activation_token!
    generate_activation_token
    save!
  end

  private

  def generate_activation_token
    @activation_token = SecureRandom.urlsafe_base64(32)
    self.activation_token_digest = self.class.digest_activation_token(@activation_token)
    self.activation_token_expires_at = ACTIVATION_TOKEN_TTL.from_now
  end
end
