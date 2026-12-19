# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'User activation emails' do
  include ActiveSupport::Testing::TimeHelpers

  describe 'GET /users/activation/new' do
    it 'renders the resend form' do
      get new_activation_users_path

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'POST /users/activation' do
    before { UserService.new.register_user(email: 'new@example.com', password: 'secret123') }

    it 'queues an email once the current link has expired' do
      travel(User::ACTIVATION_TOKEN_TTL + 1.second)

      expect { post resend_activation_users_path, params: { email: 'new@example.com' } }
        .to have_enqueued_mail(UserMailer, :activation_email)
    end

    it 'does not queue an email while the current link is still valid' do
      expect { post resend_activation_users_path, params: { email: 'new@example.com' } }
        .not_to have_enqueued_mail(UserMailer, :activation_email)
    end

    it 'gives the same response for known and unknown addresses' do
      post resend_activation_users_path, params: { email: 'new@example.com' }
      known = [response.location, flash[:notice]]

      post resend_activation_users_path, params: { email: 'nobody@example.com' }

      expect([response.location, flash[:notice]]).to eq(known)
    end
  end

  describe 'GET /users/activate/:token' do
    it 'sends an invalid link to the resend form' do
      get activate_users_path(token: 'nope')

      expect(response).to redirect_to(new_activation_users_path)
    end
  end
end
