# frozen_string_literal: true

# Sends all emails related to a User account.
class UserMailer < ApplicationMailer
  # Sends the link the user must follow to confirm their email address.
  def activation_email
    @user = params[:user]
    @activation_url = activate_users_url(token: params[:token])

    mail(to: @user.email) # subject from user_mailer.activation_email.subject
  end
end
