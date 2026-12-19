# frozen_string_literal: true

# Handles the registration of new users and the confirmation of their email address.
class UsersController < ApplicationController
  # Every resend queues an email, so limit how often it can be triggered.
  rate_limit to: 5, within: 10.minutes, only: :resend_activation,
             with: -> { redirect_to new_activation_users_path, alert: t('users.resend_activation.rate_limited') }

  def new
    @user = User.new
  end

  def create
    @user = user_service.register_user(**user_params.to_h.symbolize_keys)

    if @user.persisted?
      redirect_to new_user_path, notice: t('.success')
    else
      render :new, status: :unprocessable_content
    end
  end

  def activate
    if user_service.activate_user(params[:token])
      redirect_to new_user_path, notice: t('.success')
    else
      redirect_to new_activation_users_path, alert: t('.invalid')
    end
  end

  def new_activation; end

  def resend_activation
    user_service.resend_activation_email(params[:email])

    # Same response whether or not an email went out, to avoid revealing which addresses have an account.
    redirect_to new_activation_users_path, notice: t('.success')
  end

  private

  def user_params
    params.expect(user: %i[email password password_confirmation])
  end

  def user_service
    @user_service ||= UserService.new
  end
end
